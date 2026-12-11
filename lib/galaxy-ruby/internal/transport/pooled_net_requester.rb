# frozen_string_literal: true

module ScalarGalaxy
  module Internal
    module Transport
      # @api private
      class PooledNetRequester
        extend ScalarGalaxy::Internal::Util::SorbetRuntimeSupport

        # from the golang stdlib
        # https://github.com/golang/go/blob/c8eced8580028328fde7c03cbfcb720ce15b2358/src/net/http/transport.go#L49
        KEEP_ALIVE_TIMEOUT = 30

        DEFAULT_MAX_CONNECTIONS = [Etc.nprocessors, 99].max

        # Most origins the requester keeps a connection pool for at once.
        MAX_POOLS = 16

        # Seconds each socket wait gets once the deadline has passed between two body chunks: enough
        # for a read that finds the rest of the body already buffered, never enough to wait for more.
        ELAPSED_SOCKET_TIMEOUT = 0.001

        # @api private
        #
        # The trust store every TLS connection of this requester verifies against: OpenSSL's default
        # paths, read when the client is constructed, so `SSL_CERT_FILE` and `SSL_CERT_DIR` as they
        # stand then. A signed upload and a requested-URL fetch, which go to other hosts on connections
        # of their own, verify against this same store, so those hosts are trusted exactly as the
        # client's own are.
        #
        # @return [OpenSSL::X509::Store]
        attr_reader :cert_store

        class << self
          # @api private
          #
          # @param cert_store [OpenSSL::X509::Store]
          # @param url [URI::Generic]
          #
          # @return [Net::HTTP]
          def connect(cert_store:, url:)
            port =
              case [url.port, url.scheme]
              in [Integer, _]
                url.port
              in [nil, "http" | "ws"]
                Net::HTTP.http_default_port
              in [nil, "https" | "wss"]
                Net::HTTP.https_default_port
              end

            Net::HTTP
              .new(url.host, port)
              .tap do
                _1.use_ssl = %w[https wss].include?(url.scheme)
                _1.max_retries = 0

                (_1.cert_store = cert_store) if _1.use_ssl?
              end
          end

          # @api private
          #
          # Sets every socket timeout of `conn` to what is left of `deadline`.
          #
          # A passed deadline never reaches `Net::HTTP` as a negative or zero timeout: a negative one
          # makes the next socket wait raise `ArgumentError`, which would surface as a connection
          # error, and a zero open timeout means no timeout at all. It raises instead, which `execute`
          # maps to the SDK's timeout error, unless `finishing` is set.
          #
          # @param conn [Net::HTTP]
          # @param deadline [Float]
          # @param finishing [Boolean] whether `conn` is between two chunks of a response body. The
          #   consumer's time on the chunk it was handed can carry the deadline past, and the body may
          #   be complete already, so the timeouts drop to `ELAPSED_SOCKET_TIMEOUT` rather than
          #   raising: a read that still has to wait raises `Net::ReadTimeout`, and the next chunk's
          #   own check raises when there is more to come.
          #
          # @raise [Timeout::Error] when the deadline has already passed and `finishing` is not set
          def calibrate_socket_timeout(conn, deadline, finishing: false)
            timeout = deadline - ScalarGalaxy::Internal::Util.monotonic_secs
            unless timeout.positive?
              raise Timeout::Error, "The request did not finish within its timeout" unless finishing

              timeout = self::ELAPSED_SOCKET_TIMEOUT
            end

            conn.open_timeout = conn.read_timeout = conn.write_timeout = conn.continue_timeout = timeout
          end

          # @api private
          #
          # @param request [Hash{Symbol=>Object}] .
          #
          #   @option request [Symbol] :method
          #
          #   @option request [URI::Generic] :url
          #
          #   @option request [Hash{String=>String}] :headers
          #
          # @param blk [Proc]
          #
          # @yieldparam [String]
          # @return [Array(Net::HTTPGenericRequest, Proc)]
          def build_request(request, &blk)
            method, url, headers, body = request.fetch_values(:method, :url, :headers, :body)
            req =
              Net::HTTPGenericRequest.new(
                method.to_s.upcase,
                !body.nil?,
                method != :head,
                URI(url.to_s) # ensure we construct a URI class of the right scheme
              )

            headers.each { req[_1] = _2 }

            case body
            in nil
              req["content-length"] ||= 0 unless req["transfer-encoding"]
            in String
              req["content-length"] ||= body.bytesize.to_s unless req["transfer-encoding"]
              req.body_stream = ScalarGalaxy::Internal::Util::ReadIOAdapter.new(body, &blk)
            in StringIO
              req["content-length"] ||= body.size.to_s unless req["transfer-encoding"]
              req.body_stream = ScalarGalaxy::Internal::Util::ReadIOAdapter.new(body, &blk)
            in Pathname | IO | Enumerator
              req["transfer-encoding"] ||= "chunked" unless req["content-length"]
              req.body_stream = ScalarGalaxy::Internal::Util::ReadIOAdapter.new(body, &blk)
            end

            [req, req.body_stream&.method(:close)]
          end
        end

        # @api private
        #
        # @param url [URI::Generic]
        # @param deadline [Float]
        # @param blk [Proc]
        #
        # @raise [Timeout::Error]
        # @yieldparam [Net::HTTP]
        private def with_pool(url, deadline:, &blk)
          origin = ScalarGalaxy::Internal::Util.uri_origin(url)
          timeout = deadline - ScalarGalaxy::Internal::Util.monotonic_secs
          # A request whose deadline has already passed times out before it takes a connection, as
          # `calibrate_socket_timeout` would raise on it first thing, rather than checking one out (or
          # opening a pool for its origin) only to hand it straight back.
          raise Timeout::Error, "The request did not finish within its timeout" unless timeout.positive?

          # One pool per origin, created on first use. `@mutex` only guards the lookup: waiting for a
          # connection happens in the pool, so a full pool for one origin never blocks another's.
          evicted = nil
          pool =
            @mutex.synchronize do
              # Re-inserted on every use, so the hash's insertion order is least recently used first.
              found = @pools.delete(origin)
              found ||=
                ScalarGalaxy::Internal::Transport::ConnectionPool.new(size: @size) do
                  self.class.connect(cert_store: @cert_store, url: url)
                end
              # Origins come from redirects and next-page links as well as the base URL, so a server
              # could otherwise name a new one on every response and hold a socket open for each.
              # Past `MAX_POOLS` the least recently used pool is shut down.
              evicted = @pools.shift&.last if @pools.size >= self.class::MAX_POOLS
              @pools[origin] = found
            end
          # Outside `@mutex`, since closing a connection can wait on the network.
          evicted&.shutdown { _1.finish if _1.started? }

          pool.with(timeout: timeout, &blk)
        end

        # @api private
        #
        # @param request [Hash{Symbol=>Object}] .
        #
        #   @option request [Symbol] :method
        #
        #   @option request [URI::Generic] :url
        #
        #   @option request [Hash{String=>String}] :headers
        #
        #   @option request [Object] :body
        #
        #   @option request [Float] :deadline
        #
        # @return [Array(Integer, Net::HTTPResponse, Enumerable<String>)]
        def execute(request)
          url, deadline = request.fetch_values(:url, :deadline)

          finished = false

          # rubocop:disable-next Metrics/BlockLength
          enum =
            Enumerator.new do |y|
              next if finished

              with_pool(url, deadline: deadline) do |conn|
                eof = false
                closing = nil
                ::Thread.handle_interrupt(Object => :never) do
                  ::Thread.handle_interrupt(Object => :immediate) do
                    req, closing =
                      self
                      .class
                      .build_request(request) { self.class.calibrate_socket_timeout(conn, deadline) }

                    self.class.calibrate_socket_timeout(conn, deadline)
                    unless conn.started?
                      conn.keep_alive_timeout = self.class::KEEP_ALIVE_TIMEOUT
                      conn.start
                    end

                    self.class.calibrate_socket_timeout(conn, deadline)
                    ::Kernel.catch(:jump) do
                      conn.request(req) do |rsp|
                        y << [req, rsp]
                        ::Kernel.throw(:jump) if finished

                        rsp.read_body do |bytes|
                          # A chunk read once the deadline has passed means the body did not finish
                          # within it. Checked here, not only before a wait, because a read that finds
                          # bytes already buffered never waits, so a server that keeps a body coming
                          # would otherwise outlast the deadline indefinitely.
                          self.class.calibrate_socket_timeout(conn, deadline)
                          y << bytes.force_encoding(Encoding::BINARY)
                          ::Kernel.throw(:jump) if finished

                          self.class.calibrate_socket_timeout(conn, deadline, finishing: true)
                        end
                        eof = true
                      end
                    end
                  end
                ensure
                  begin
                    conn.finish if !eof && conn&.started?
                  ensure
                    closing&.call
                  end
                end
              end
              # `request: nil`, as every other error site passes: the built request carries the client's
              # credential headers, and an error is the kind of object that gets logged or inspected.
            rescue Timeout::Error
              raise ScalarGalaxy::Errors::APITimeoutError.new(
                url: url,
                request: nil
              )
            rescue StandardError
              raise ScalarGalaxy::Errors::APIConnectionError.new(
                url: url,
                request: nil
              )
            end

          _, response = enum.next
          # The URL this hop requested, so `RawResponse#url` is the URL as sent on every Ruby: before
          # 3.3, `Net::HTTP` drops a `user:password@` part from the request it sends, and so from the
          # `uri` it hands the response.
          response.uri = url
          body =
            ScalarGalaxy::Internal::Util.fused_enum(enum, external: true) do
              finished = true
              loop { enum.next }
            end
          [Integer(response.code), response, body]
        end

        # @api private
        #
        # @param size [Integer]
        def initialize(size: self.class::DEFAULT_MAX_CONNECTIONS)
          @mutex = Mutex.new
          @size = size
          @cert_store = OpenSSL::X509::Store.new.tap(&:set_default_paths)
          @pools = {}
        end

        define_sorbet_constant!(:Request) do
          T.type_alias do
            {
              method: Symbol,
              url: URI::Generic,
              headers: T::Hash[String, String],
              body: T.anything,
              deadline: Float
            }
          end
        end
      end
    end
  end
end
