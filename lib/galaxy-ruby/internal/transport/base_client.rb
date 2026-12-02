# frozen_string_literal: true

module ScalarGalaxy
  module Internal
    module Transport
      # @api private
      #
      # @abstract
      class BaseClient
        extend ScalarGalaxy::Internal::Util::SorbetRuntimeSupport

        # from whatwg fetch spec
        MAX_REDIRECTS = 20

        # Longest wait, in seconds, a `retry-after-ms` or `Retry-After` header may ask for before the
        # client's own backoff is used instead.
        MAX_RETRY_AFTER = 60

        # rubocop:disable-next Style/MutableConstant
        PLATFORM_HEADERS = {
          "x-scalar-arch" => ScalarGalaxy::Internal::Util.arch,
          "x-scalar-lang" => "ruby",
          "x-scalar-os" => ScalarGalaxy::Internal::Util.os,
          "x-scalar-package-version" => ScalarGalaxy::VERSION,
          "x-scalar-runtime" => ::RUBY_ENGINE,
          "x-scalar-runtime-version" => ::RUBY_ENGINE_VERSION
        }

        class << self
          # @api private
          #
          # @param req [Hash{Symbol=>Object}]
          #
          # @raise [ArgumentError]
          def validate!(req)
            keys = %i[method path query headers body unwrap page stream model security options]
            case req
            in Hash
              req.each_key do |k|
                unless keys.include?(k)
                  raise ArgumentError.new("Request `req` keys must be one of #{keys}, got #{k.inspect}")
                end
              end
            else
              raise ArgumentError.new("Request `req` must be a Hash or RequestOptions, got #{req.inspect}")
            end
          end

          # @api private
          #
          # @param status [Integer]
          # @param headers [Hash{String=>String}]
          #
          # @return [Boolean]
          def should_retry?(status, headers:)
            coerced = ScalarGalaxy::Internal::Util.coerce_boolean(headers["x-should-retry"])
            case [coerced, status]
            in [true | false, _]
              coerced
            in [_, 408 | 409 | 429 | 500..]
              # retry on:
              # 408: timeouts
              # 409: locks
              # 429: rate limits
              # 500+: unknown errors
              true
            else
              false
            end
          end

          # @api private
          #
          # The wait in seconds a `retry-after-ms` or `Retry-After` header asks for, when it is a
          # finite value over zero and at most {MAX_RETRY_AFTER}; otherwise `nil`, and the caller backs
          # off on its own schedule.
          #
          # Both headers come from the server, so neither is trusted: a negative or past value would
          # make `sleep` raise, and an hour or `1e400` would park the call. `Retry-After` is seconds
          # or an HTTP date; a date that does not parse is ignored rather than raised.
          #
          # @param headers [Hash{String=>String}, Net::HTTPResponse]
          #
          # @return [Float, nil]
          def retry_after(headers)
            millis = Float(headers["retry-after-ms"], exception: false)
            if millis&.finite? && millis.positive? && millis <= self::MAX_RETRY_AFTER * 1000
              return millis / 1000
            end

            header = headers["retry-after"]
            return nil if header.nil?

            seconds = Float(header, exception: false)
            seconds ||=
              begin
                Time.httpdate(header.to_s) - Time.now
              rescue ArgumentError, RangeError
                nil
              end
            seconds.to_f if seconds&.finite? && seconds.positive? && seconds <= self::MAX_RETRY_AFTER
          end

          # @api private
          #
          # Whether a response is a redirect the client follows: a 301, 302, 303, 307 or 308 that
          # names a `location`, the statuses the fetch spec follows. A 300 only offers choices, a 304
          # tells a conditional request its copy is current, and a redirect with no `location` names
          # no target, so `send_request` treats each as the server's answer and raises it as a status
          # error, as it does a 4xx.
          #
          # @param status [Integer]
          # @param headers [Hash{String=>String}]
          #
          # @return [Boolean]
          def redirect?(status, headers:)
            case status
            in 301 | 302 | 303 | 307 | 308
              # Net::HTTP strips a blank `location` to "", which `URI.join` resolves to the request's
              # own URL, so it would be re-requested until the redirect limit.
              !headers["location"].to_s.strip.empty?
            else
              false
            end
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
          #   @option request [Integer] :max_retries
          #
          #   @option request [Float] :timeout
          #
          # @param status [Integer]
          #
          # @param response_headers [Hash{String=>String}]
          #
          # @param base_url [URI::Generic] the client's base URL, whose origin is the only one its
          #   credentials belong to
          #
          # @param credential_headers [Array<String>] lowercase names of the client's header
          #   credentials, its `auth_header_keys`
          #
          # @return [Hash{Symbol=>Object}]
          def follow_redirect(request, status:, response_headers:, base_url:, credential_headers:)
            method, url, headers = request.fetch_values(:method, :url, :headers)
            # `send_request` only passes a response `redirect?` accepted. The rescue covers a call
            # handed a 3xx with no `location` (`ArgumentError`), and a `location` that is not a valid
            # URI reference (`URI::Error`), such as one with a space or a bad `%` escape, or two
            # `Location` headers Net::HTTP joined into "/a, /b".
            location =
              Kernel.then do
                URI.join(url, response_headers["location"])
              rescue ArgumentError, URI::Error
                message = "Server responded with status #{status} but no valid location header."
                raise ScalarGalaxy::Errors::APIConnectionError.new(
                  url: url,
                  response: response_headers,
                  message: message
                )
              end

            request = {**request, url: location}

            case [url.scheme, location.scheme]
            in ["https", "http"]
              message = "Tried to redirect to a insecure URL"
              raise ScalarGalaxy::Errors::APIConnectionError.new(
                url: url,
                response: response_headers,
                message: message
              )
            else
              nil
            end

            # from whatwg fetch spec
            case [status, method]
            in [301 | 302, :post] | [303, _]
              drop = %w[content-encoding content-language content-length content-location content-type]
              request = {
                **request,
                method: method == :head ? :head : :get,
                headers: headers.except(*drop),
                body: nil
              }
            else
            end

            # from undici
            if ScalarGalaxy::Internal::Util.uri_origin(url) !=
               ScalarGalaxy::Internal::Util.uri_origin(location)
              drop = %w[authorization cookie host proxy-authorization]
              request = {**request, headers: request.fetch(:headers).except(*drop)}
            end

            # The list above only knows the standard credential headers, so an API key sent in a
            # header of its own (`x-api-key`) would otherwise follow any redirect to a foreign host,
            # and a 307/308 would carry the method and body with it. The drop is sticky: nothing
            # re-adds a header once it is gone, so a chain that returns to the client's origin after
            # a foreign hop still arrives without it.
            if ScalarGalaxy::Internal::Util.uri_origin(base_url) !=
               ScalarGalaxy::Internal::Util.uri_origin(location)
              request = {**request, headers: request.fetch(:headers).except(*credential_headers)}
            end

            request
          end

          # @api private
          #
          # @param status [Integer, ScalarGalaxy::Errors::APIConnectionError]
          # @param stream [Enumerable<String>, nil]
          def reap_connection!(status, stream:)
            case status
            in ..199 | 300..499
              stream&.each { next }
            in ScalarGalaxy::Errors::APIConnectionError | 500.. then
              ScalarGalaxy::Internal::Util.close_fused!(stream)
            else
            end
          end
        end

        # @return [URI::Generic]
        attr_reader :base_url

        # @return [Float]
        attr_reader :timeout

        # @return [Integer]
        attr_reader :max_retries

        # @return [Float]
        attr_reader :initial_retry_delay

        # @return [Float]
        attr_reader :max_retry_delay

        # @return [Hash{String=>String}]
        attr_reader :headers

        # @return [String, nil]
        attr_reader :idempotency_header

        # @api private
        # @return [ScalarGalaxy::Internal::Transport::PooledNetRequester]
        attr_reader :requester

        # @api private
        #
        # @param base_url [String]
        # @param timeout [Float]
        # @param max_retries [Integer]
        # @param initial_retry_delay [Float]
        # @param max_retry_delay [Float]
        # @param headers [Hash{String=>String, Integer, Array<String, Integer, nil>, nil}]
        # @param idempotency_header [String, nil]
        def initialize(
          base_url:,
          timeout: 0.0,
          max_retries: 0,
          initial_retry_delay: 0.0,
          max_retry_delay: 0.0,
          headers: {},
          idempotency_header: nil
        )
          @requester = ScalarGalaxy::Internal::Transport::PooledNetRequester.new
          @headers =
            ScalarGalaxy::Internal::Util.normalized_headers(
              self.class::PLATFORM_HEADERS,
              {
                "accept" => "application/json",
                "content-type" => "application/json",
                "user-agent" => user_agent
              },
              headers
            )
          @base_url_components = ScalarGalaxy::Internal::Util.parse_uri(base_url)
          @base_url = ScalarGalaxy::Internal::Util.unparse_uri(@base_url_components)
          @idempotency_header = idempotency_header&.to_s&.downcase
          @timeout = timeout
          @max_retries = max_retries
          @initial_retry_delay = initial_retry_delay
          @max_retry_delay = max_retry_delay
        end

        # @api private
        #
        # @return [Hash{String=>String}]
        private def auth_headers = {}

        # @api private
        #
        # The credential headers one request is sent with, given the security requirement groups its
        # operation passes as `security:` (`nil` for the client's default). A client that scopes its
        # credentials per operation overrides this; every other one sends all of `auth_headers`.
        #
        # @param _security [Array<Array<String>>, nil]
        #
        # @return [Hash{String=>String}]
        private def auth_headers_for(_security) = auth_headers

        # @api private
        #
        # Lowercased names of every header credential `auth_headers` can write, whether or not the
        # client holds a value for it. A redirect that leaves the base URL's origin drops these, so a
        # key passed per call through `extra_headers` is dropped the same as one the client holds.
        #
        # @return [Array<String>]
        private def auth_header_keys = []

        # @api private
        #
        # Credentials the client sends as query parameters, merged under each request's own query
        # so a per-request or `extra_query` value still wins.
        #
        # @return [Hash{String=>String}]
        private def auth_query = {}

        # @api private
        #
        # The query credentials one request is sent with, given the security requirement groups its
        # operation passes as `security:`; a client that scopes its credentials per operation
        # overrides this, every other one sends all of `auth_query`.
        #
        # @param _security [Array<Array<String>>, nil]
        #
        # @return [Hash{String=>String}]
        private def auth_query_for(_security) = auth_query

        # @api private
        #
        # Wire names of every query-carried credential, whether or not the client holds a value for
        # it. Redaction and redirects key off these rather than off `auth_query`, which drops unset
        # values: a key passed per call through `extra_query` travels under the same name.
        #
        # @return [Array<String>]
        private def auth_query_keys = []

        # @api private
        #
        # The URL with every `auth_query_keys` credential's value replaced, for anything that outlives the
        # request: error messages and `#url`, `#inspect`, and the stream that raises from a frame. Those
        # end up in logs and error trackers, and a query-carried key must not travel with them.
        #
        # @param url [URI::Generic, nil]
        #
        # @return [URI::Generic, nil]
        private def redact_url(url)
          secrets = auth_query_keys
          return url if secrets.empty? || url.nil? || url.query.nil?

          query = ScalarGalaxy::Internal::Util.decode_query(url.query)
          secrets.each { query[_1] = ["REDACTED"] if query.key?(_1) }
          redacted = url.dup
          redacted.query = ScalarGalaxy::Internal::Util.encode_query(query)
          redacted
        end

        # @api private
        #
        # A redirect rebuilds the URL from the `Location` header, which drops the query credential.
        # It is merged back only while the whole chain has stayed on the client's own origin —
        # compared with the base URL, never the previous hop. Once any hop leaves it (`left_origin`),
        # the key is never re-sent, even to a later hop back on the API, as `follow_redirect` drops
        # the header credentials (`Authorization`, `Cookie` and every `auth_header_keys` name) once
        # a hop leaves it, for good; a 307/308 from a foreign host would otherwise replay the
        # original method and body, with the key, at a path it picks.
        # Both origins go through `Util.uri_origin`, so an explicit default port on either side
        # (`https://api.x.com:443`) compares equal to none. The values re-sent are the ones the
        # original request carried (a per-call `extra_query` key included), and a value the server
        # already put in `Location` is left alone: missing credentials are appended to its query
        # string as-is, never decoded and re-encoded, so flags, `;`, key order and signed values
        # survive byte for byte. The error URL is refreshed either way.
        #
        # @param previous [Hash{Symbol=>Object}]
        # @param redirected [Hash{Symbol=>Object}]
        #
        # @return [Hash{Symbol=>Object}]
        private def reauthorize_redirect(previous, redirected)
          sent =
            previous.fetch(:auth_query_sent) do
              carried = ScalarGalaxy::Internal::Util.decode_query(previous.fetch(:url).query)
              auth_query_keys.to_h { [_1, carried[_1]] }.reject { |_, values| values.empty? }
            end
          to = redirected.fetch(:url)
          left =
            previous.fetch(:left_origin, false) ||
            ScalarGalaxy::Internal::Util.uri_origin(to) !=
            ScalarGalaxy::Internal::Util.uri_origin(@base_url)
          present = ScalarGalaxy::Internal::Util.decode_query(to.query)
          missing = left ? {} : sent.reject { |key, _| present.key?(key) }
          unless missing.empty?
            appended = ScalarGalaxy::Internal::Util.encode_query(missing)
            to = to.dup
            to.query = to.query.to_s.empty? ? appended : "#{to.query}&#{appended}"
          end
          {**redirected, url: to, error_url: redact_url(to), auth_query_sent: sent, left_origin: left}
        end

        # @api private
        #
        # A literal rather than `self.class.name`: a class name is namespaced (`Acme::Client`), and
        # `:` is not a token character (RFC 9110 §5.6.2).
        #
        # @return [String]
        private def user_agent = "ScalarGalaxy/Ruby #{ScalarGalaxy::VERSION}"

        # @api private
        #
        # @return [String]
        private def generate_idempotency_key = "scalar-ruby-retry-#{SecureRandom.uuid}"

        # @api private
        #
        # @param req [Hash{Symbol=>Object}] .
        #
        #   @option req [Symbol] :method
        #
        #   @option req [String, Array<String>] :path
        #
        #   @option req [Hash{String=>Array<String>, String, nil}, nil] :query
        #
        #   @option req [Hash{String=>String, Integer, Array<String, Integer, nil>, nil}, nil] :headers
        #
        #   @option req [Object, nil] :body
        #
        #   @option req [Symbol, Integer, Array<Symbol, Integer>, Proc, nil] :unwrap
        #
        #   @option req [Class<ScalarGalaxy::Internal::Type::BasePage>, nil] :page
        #
        #   @option req [Class<ScalarGalaxy::Internal::Type::BaseStream>, nil] :stream
        #
        #   @option req [ScalarGalaxy::Internal::Type::Converter, Class, nil] :model
        #
        #   @option req [Array<Array<String>>, nil] :security
        #
        # @param opts [Hash{Symbol=>Object}] .
        #
        #   @option opts [String, nil] :idempotency_key
        #
        #   @option opts [Hash{String=>Array<String>, String, nil}, nil] :extra_query
        #
        #   @option opts [Hash{String=>String, nil}, nil] :extra_headers
        #
        #   @option opts [Object, nil] :extra_body
        #
        #   @option opts [Integer, nil] :max_retries
        #
        #   @option opts [Float, nil] :timeout
        #
        # @return [Hash{Symbol=>Object}]
        private def build_request(req, opts)
          method, uninterpolated_path = req.fetch_values(:method, :path)

          path = ScalarGalaxy::Internal::Util.interpolate_path(uninterpolated_path)

          query = ScalarGalaxy::Internal::Util.deep_merge(
            auth_query_for(req[:security]),
            req[:query].to_h,
            opts[:extra_query].to_h
          )

          # The client's defaults, its credentials and the operation's own headers each may carry a
          # `cookie`, and a plain merge would let the operation's cookie parameters replace the
          # credential cookie. Those three are merged by cookie name instead; `extra_headers` still
          # replaces the whole header, as it replaces any other.
          sources =
            [@headers, auth_headers_for(req[:security]), req[:headers].to_h].map do
              ScalarGalaxy::Internal::Util.normalized_headers(_1)
            end
          merged = ScalarGalaxy::Internal::Util.normalized_headers(*sources)
          # A local rather than an inline block: under a long module name the inline form is broken
          # inside its braces, and the multi-line `{ }` block that leaves is a `Style` offense.
          cookies = sources.map { _1["cookie"] }
          cookie = ScalarGalaxy::Internal::Util.merge_cookies(*cookies)
          merged["cookie"] = cookie unless cookie.nil?
          headers =
            ScalarGalaxy::Internal::Util.normalized_headers(merged, opts[:extra_headers].to_h)

          # A generated key goes on every method but `GET`, the HTTP-idempotent ones included: that a
          # method is idempotent by RFC does not make a server's side effects safe to replay. A
          # caller's own key is sent on any method, `GET` too. Built once here, it is resent on retries.
          if @idempotency_header && !headers.key?(@idempotency_header) &&
             (method.to_s.downcase != "get" || opts.key?(:idempotency_key))
            headers[@idempotency_header] = opts.fetch(:idempotency_key) { generate_idempotency_key }
          end

          headers["x-scalar-retry-count"] = "0" unless headers.key?("x-scalar-retry-count")

          timeout = opts.fetch(:timeout, @timeout).to_f.clamp(0..)
          headers["x-scalar-timeout"] = timeout.to_s unless headers.key?("x-scalar-timeout") || timeout.zero?

          headers.reject! { |_, v| v.to_s.empty? }

          body =
            case method
            in :get | :head | :options | :trace
              nil
            else
              ScalarGalaxy::Internal::Util.deep_merge(*[req[:body], opts[:extra_body]].compact)
            end

          # Generated methods always pass `req[:body]` for operations that define a
          # request body, so only elide the content-type header when the operation
          # has no body at all, not when an optional body param was omitted.
          headers.delete("content-type") if body.nil? && !req.key?(:body)

          url =
            ScalarGalaxy::Internal::Util.join_parsed_uri(
              @base_url_components,
              {**req, path: path, query: query}
            )
          headers, encoded = ScalarGalaxy::Internal::Util.encode_content(headers, body)
          {
            method: method,
            url: url,
            error_url: redact_url(url),
            headers: headers,
            body: encoded,
            max_retries: opts.fetch(:max_retries, @max_retries),
            timeout: timeout
          }
        end

        # @api private
        #
        # @param headers [Hash{String=>String}]
        # @param retry_count [Integer]
        #
        # @return [Float]
        private def retry_delay(headers, retry_count:)
          asked = self.class.retry_after(headers)
          return asked if asked

          scale = retry_count**2
          jitter = 1 - (0.25 * rand)
          (@initial_retry_delay * scale * jitter).clamp(0, @max_retry_delay)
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
        #   @option request [Integer] :max_retries
        #
        #   @option request [Float] :timeout
        #
        # @param redirect_count [Integer]
        #
        # @param retry_count [Integer]
        #
        # @param send_retry_header [Boolean]
        #
        # @raise [ScalarGalaxy::Errors::APIError]
        # @return [Array(Integer, Net::HTTPResponse, Enumerable<String>)]
        def send_request(request, redirect_count:, retry_count:, send_retry_header:)
          url, headers, max_retries, timeout = request.fetch_values(:url, :headers, :max_retries, :timeout)
          input = {
            **request.except(:timeout),
            deadline: ScalarGalaxy::Internal::Util.monotonic_secs + timeout
          }

          headers["x-scalar-retry-count"] = retry_count.to_s if send_retry_header

          begin
            status, response, stream = @requester.execute(input)
          rescue ScalarGalaxy::Errors::APIConnectionError => e
            status = e
          end
          headers = ScalarGalaxy::Internal::Util.normalized_headers(response&.each_header&.to_h)

          redirect = status.is_a?(Integer) && self.class.redirect?(status, headers: headers)

          case status
          in ..299
            [status, response, stream]
          in Integer if redirect && redirect_count >= self.class::MAX_REDIRECTS
            self.class.reap_connection!(status, stream: stream)

            message = "Failed to complete the request within #{self.class::MAX_REDIRECTS} redirects."
            raise ScalarGalaxy::Errors::APIConnectionError.new(
              url: url,
              response: response,
              message: message
            )
          in Integer if redirect
            self.class.reap_connection!(status, stream: stream)

            request =
              reauthorize_redirect(
                request,
                self.class.follow_redirect(
                  request,
                  status: status,
                  response_headers: headers,
                  base_url: @base_url,
                  credential_headers: auth_header_keys
                )
              )
            send_request(
              request,
              redirect_count: redirect_count + 1,
              retry_count: retry_count,
              send_retry_header: send_retry_header
            )
          in ScalarGalaxy::Errors::APIConnectionError if retry_count >= max_retries
            raise status
          # Any other 3xx — a 304 answering a conditional request, a 300, a redirect status without a
          # `location` — is the server's answer rather than a hop, so it fails as a status error, like a 4xx.
          in (300..) if retry_count >= max_retries || !self.class.should_retry?(status, headers: headers)
            # Read only for the error's `body`, so only its first `MAX_ERROR_BODY_BYTES` are kept and
            # the rest is never read: a server cannot make an error cost more than that in memory.
            decoded =
              Kernel.then do
                ScalarGalaxy::Internal::Util.decode_content(
                  headers,
                  stream: stream,
                  suppress_error: true,
                  truncate_at: ScalarGalaxy::Internal::Util::MAX_ERROR_BODY_BYTES
                )
              ensure
                self.class.reap_connection!(status, stream: stream)
              end

            raise ScalarGalaxy::Errors::APIStatusError.for(
              url: request.fetch(:error_url, url),
              status: status,
              headers: headers,
              body: decoded,
              request: nil,
              response: response
            )
          in 300.. | ScalarGalaxy::Errors::APIConnectionError
            self.class.reap_connection!(status, stream: stream)

            delay = retry_delay(response || {}, retry_count: retry_count)
            sleep(delay)

            send_request(
              request,
              redirect_count: redirect_count,
              retry_count: retry_count + 1,
              send_retry_header: send_retry_header
            )
          end
        end

        # Execute the request specified by `req`. This is the method that all resource
        # methods call into.
        #
        # @overload request(method, path, query: {}, headers: {}, body: nil, unwrap: nil, page: nil, stream: nil, model: ScalarGalaxy::Internal::Type::Unknown, options: {})
        #
        # @param method [Symbol]
        #
        # @param path [String, Array<String>]
        #
        # @param query [Hash{String=>Array<String>, String, nil}, nil]
        #
        # @param headers [Hash{String=>String, Integer, Array<String, Integer, nil>, nil}, nil]
        #
        # @param body [Object, nil]
        #
        # @param unwrap [Symbol, Integer, Array<Symbol, Integer>, Proc, nil]
        #
        # @param page [Class<ScalarGalaxy::Internal::Type::BasePage>, nil]
        #
        # @param stream [Class<ScalarGalaxy::Internal::Type::BaseStream>, nil]
        #
        # @param model [ScalarGalaxy::Internal::Type::Converter, Class, nil]
        #
        # @param options [ScalarGalaxy::RequestOptions, Hash{Symbol=>Object}, nil] .
        #
        #   @option options [String, nil] :idempotency_key
        #
        #   @option options [Hash{String=>Array<String>, String, nil}, nil] :extra_query
        #
        #   @option options [Hash{String=>String, nil}, nil] :extra_headers
        #
        #   @option options [Object, nil] :extra_body
        #
        #   @option options [Integer, nil] :max_retries
        #
        #   @option options [Float, nil] :timeout
        #
        # @raise [ScalarGalaxy::Errors::APIError]
        # @return [Object]
        def request(req)
          self.class.validate!(req)
          model = req.fetch(:model) { ScalarGalaxy::Internal::Type::Unknown }
          opts = req[:options].to_h
          unwrap = req[:unwrap]
          ScalarGalaxy::RequestOptions.validate!(opts)
          request = build_request(req.except(:options), opts)
          url = request.fetch(:url)

          # Don't send the current retry count in the headers if the caller modified the header defaults.
          send_retry_header = request.fetch(:headers)["x-scalar-retry-count"] == "0"
          status, response, stream =
            begin
              send_request(request, redirect_count: 0, retry_count: 0, send_retry_header: send_retry_header)
            rescue ScalarGalaxy::Errors::APIError => e
              # Connection, timeout and redirect errors are raised with the dialed URL; their messages
              # carry none, so redacting the attribute is enough.
              e.url = redact_url(e.url)
              raise
            end

          headers = ScalarGalaxy::Internal::Util.normalized_headers(response.each_header.to_h)
          # Only an operation declared to return raw bytes reads its body whole; every other buffered
          # body is capped, since the response's own content type cannot be trusted to say which it is.
          decoded =
            ScalarGalaxy::Internal::Util.decode_content(
              headers,
              stream: stream,
              download: model == StringIO
            )
          # Builds what the method returns; `client` is the one a page fetches its next page with.
          parse = lambda do |client|
            case req
            in stream: Class => st
              st.new(
                model: model,
                url: request.fetch(:error_url, url),
                status: status,
                headers: headers,
                response: response,
                unwrap: unwrap,
                stream: decoded
              )
            in page: Class => page
              page.new(client: client, req: req, headers: headers, page_data: decoded)
            else
              unwrapped = ScalarGalaxy::Internal::Util.dig(decoded, unwrap)
              ScalarGalaxy::Internal::Type::Converter.coerce(model, unwrapped)
            end
          end
          # A copy `with_raw_response` made hands back the status and headers and defers the value to
          # `parse`. The body is already read (for a stream, its decoder is already set up), so the
          # connection is released exactly as the ordinary call releases it. The value is built against
          # the client the copy was made from, so a page's `next_page` returns a page again rather than
          # another raw response.
          parent = @raw_response_parent
          return parse.call(self) if parent.nil?

          ScalarGalaxy::Internal::RawResponse.new(
            status: status,
            headers: headers,
            url: redact_url(response.uri || url)
          ) do
            parse.call(parent)
          end
        end

        # @api private
        #
        # A copy of this client whose requests return a {ScalarGalaxy::Internal::RawResponse}
        # instead of the decoded value. The generated `with_raw_response` proxies call their methods
        # through it; it shares this client's options and connection pool.
        #
        # Called on such a copy, it copies the client the copy was made from, so a page is never built
        # against a copy and `next_page` stays an ordinary call.
        #
        # @return [self]
        def raw_response_client
          base = @raw_response_parent || self
          copy = base.dup
          copy.raw_response_parent = base
          copy
        end

        # @api private
        #
        # @param client [ScalarGalaxy::Internal::Transport::BaseClient]
        protected def raw_response_parent=(client)
          @raw_response_parent = client
        end

        # @api private
        #
        # @return [String]
        def inspect
          # rubocop:disable-next Layout/LineLength
          "#<#{self.class.name}:0x#{object_id.to_s(16)} base_url=#{@base_url} max_retries=#{@max_retries} timeout=#{@timeout}>"
        end

        define_sorbet_constant!(:RequestComponents) do
          T.type_alias do
            {
              method: Symbol,
              path: T.any(String, T::Array[String]),
              query: T.nilable(T::Hash[String, T.nilable(T.any(T::Array[String], String))]),
              headers:
                T.nilable(
                  T::Hash[
                    String,
                    T.nilable(T.any(String, Integer, T::Array[T.nilable(T.any(String, Integer))]))
                  ]
                ),
              body: T.nilable(T.anything),
              unwrap:
                T.nilable(
                  T.any(
                    Symbol,
                    Integer,
                    T::Array[T.any(Symbol, Integer)],
                    T.proc.params(arg0: T.anything).returns(T.anything)
                  )
                ),
              page:
                T.nilable(
                  T::Class[
                    ScalarGalaxy::Internal::Type::BasePage[
                      ScalarGalaxy::Internal::Type::BaseModel
                    ]
                  ]
                ),
              stream: T.nilable(T::Class[T.anything]),
              model: T.nilable(ScalarGalaxy::Internal::Type::Converter::Input),
              options: T.nilable(ScalarGalaxy::RequestOptions::OrHash)
            }
          end
        end
        define_sorbet_constant!(:RequestInput) do
          T.type_alias do
            {
              method: Symbol,
              url: URI::Generic,
              headers: T::Hash[String, String],
              body: T.anything,
              max_retries: Integer,
              timeout: Float
            }
          end
        end
      end
    end
  end
end
