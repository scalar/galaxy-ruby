# frozen_string_literal: true

module ScalarGalaxy
  module Internal
    # @api private
    module Util
      # @api private
      #
      # @return [Float]
      def self.monotonic_secs = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      # @api private
      #
      # @param ns [Module, Class]
      #
      # @return [Enumerable<Module, Class>]
      def self.walk_namespaces(ns)
        ns
          .constants(false)
          .lazy
          .flat_map do
            case (c = ns.const_get(_1, false))
            in Module | Class
              walk_namespaces(c)
            else
              []
            end
          end
          .chain([ns])
      end

      class << self
        # @api private
        #
        # @return [String]
        def arch
          case (arch = RbConfig::CONFIG["arch"])&.downcase
          in nil
            "unknown"
          in /aarch64|arm64/
            "arm64"
          in /x86_64/
            "x64"
          in /arm/
            "arm"
          else
            "other:#{arch}"
          end
        end

        # @api private
        #
        # @return [String]
        def os
          case (host = RbConfig::CONFIG["host_os"])&.downcase
          in nil
            "Unknown"
          in /linux/
            "Linux"
          in /darwin/
            "MacOS"
          in /freebsd/
            "FreeBSD"
          in /openbsd/
            "OpenBSD"
          in /mswin|mingw|cygwin|ucrt/
            "Windows"
          else
            "Other:#{host}"
          end
        end
      end

      class << self
        # @api private
        #
        # @param input [Object]
        #
        # @return [Boolean]
        def primitive?(input)
          case input
          in true | false | Numeric | Symbol | String
            true
          else
            false
          end
        end

        # @api private
        #
        # @param input [String, Boolean]
        #
        # @return [Boolean, Object]
        def coerce_boolean(input)
          case input.is_a?(String) ? input.downcase : input
          in "true"
            true
          in "false"
            false
          else
            input
          end
        end

        # @api private
        #
        # @param input [String, Boolean]
        #
        # @raise [ArgumentError]
        # @return [Boolean, nil]
        def coerce_boolean!(input)
          case coerce_boolean(input)
          in true | false | nil => coerced
            coerced
          else
            raise ArgumentError.new("Unable to coerce #{input.inspect} into boolean value")
          end
        end

        # @api private
        #
        # @param input [String, Integer]
        #
        # @return [Integer, Object]
        def coerce_integer(input)
          Integer(input, exception: false) || input
        end

        # @api private
        #
        # @param input [String, Integer, Float]
        #
        # @return [Float, Object]
        def coerce_float(input)
          Float(input, exception: false) || input
        end

        # @api private
        #
        # @param input [Object]
        #
        # @return [Hash{Object=>Object}, Object]
        def coerce_hash(input)
          case input
          in NilClass | Array | Set | Enumerator | StringIO | IO
            input
          else
            input.respond_to?(:to_h) ? input.to_h : input
          end
        end

        # @api private
        #
        # @param input [Object]
        #
        # @raise [ArgumentError]
        # @return [Hash{Object=>Object}, nil]
        def coerce_hash!(input)
          case coerce_hash(input)
          in Hash | nil => coerced
            coerced
          else
            message =
              "Expected a #{Hash} or #{ScalarGalaxy::Internal::Type::BaseModel}, got #{input.inspect}"
            raise ArgumentError.new(message)
          end
        end
      end

      class << self
        # @api private
        #
        # @param lhs [Object]
        # @param rhs [Object]
        # @param concat [Boolean]
        #
        # @return [Object]
        private def deep_merge_lr(lhs, rhs, concat: false)
          case [lhs, rhs, concat]
          in [Hash, Hash, _]
            lhs.merge(rhs) { deep_merge_lr(_2, _3, concat: concat) }
          in [Array, Array, true]
            lhs.concat(rhs)
          else
            rhs
          end
        end

        # @api private
        #
        # Recursively merge one hash with another. If the values at a given key are not
        # both hashes, just take the new value.
        #
        # @param values [Array<Object>]
        #
        # @param sentinel [Object, nil] the value to return if no values are provided.
        #
        # @param concat [Boolean] whether to merge sequences by concatenation.
        #
        # @return [Object]
        def deep_merge(*values, sentinel: nil, concat: false)
          case values
          in [value, *values]
            values.reduce(value) { |acc, val| deep_merge_lr(acc, val, concat: concat) }
          else
            sentinel
          end
        end

        # @api private
        #
        # @param data [Hash{Symbol=>Object}, Array<Object>, Object]
        # @param pick [Symbol, Integer, Array<Symbol, Integer>, Proc, nil]
        # @param blk [Proc, nil]
        #
        # @return [Object, nil]
        def dig(data, pick, &blk)
          case [data, pick]
          in [_, nil]
            data
          in [Hash, Symbol] | [Array, Integer]
            data.fetch(pick) { blk&.call }
          in [Hash | Array, Array]
            pick.reduce(data) do |acc, key|
              case acc
              in Hash if acc.key?(key)
                acc.fetch(key)
              in Array if key.is_a?(Integer) && key < acc.length
                acc[key]
              else
                return blk&.call
              end
            end
          in [_, Proc]
            pick.call(data)
          else
            blk&.call
          end
        end
      end

      # @type [Regexp]
      #
      # https://www.rfc-editor.org/rfc/rfc3986.html#section-3.3
      RFC_3986_NOT_PCHARS = /[^A-Za-z0-9\-._~!$&'()*+,;=:@]+/

      # What the SDK prints in place of a credential: a URL's userinfo or a credential query value.
      PRINTED_MASK = "***"

      # Query and fragment keys whose value is masked in printed text whatever the SDK's own
      # credentials are, matched ignoring ASCII case: the common token, key, secret and signing names
      # a URL in a log line, an error body or a `Link` header may carry.
      COMMON_QUERY_CREDENTIAL_KEYS = %w[
        access_token
        api-key
        api_key
        apikey
        auth
        auth_token
        client_assertion
        client_secret
        id_token
        key
        password
        private_token
        refresh_token
        secret
        sig
        signature
        token
        x-amz-credential
        x-amz-security-token
        x-amz-signature
        x-api-key
        x-goog-credential
        x-goog-signature
      ].freeze

      # The keys printed text masks: the SDK's own query-carried credentials, then the common names.
      PRINTED_QUERY_KEYS = (["api_key"] + COMMON_QUERY_CREDENTIAL_KEYS).uniq.freeze

      # {PRINTED_QUERY_KEYS} as {redact_query} compares them, worked out once rather than for every
      # string an error body holds: ASCII-lowercased bytes, without an empty name, which would mask
      # the value of every bare `?=`.
      PRINTED_QUERY_KEYS_LOWERED =
        PRINTED_QUERY_KEYS.map { _1.downcase(:ascii).b }.uniq.reject(&:empty?).freeze

      # Where a userinfo run may start: `//`, or `\/\/` as an encoder that escapes slashes writes it.
      USERINFO_RUN_START = %r{//|\\/\\/}

      # What ends a userinfo run: ASCII whitespace, `"`, `<`, `>`, a backtick, `?` or `#`.
      USERINFO_RUN_END = /[ \t\n\r\f\v"<>`?#]/

      # Where a credential key may start: after `?`, `&`, `#`, or `\u0026` (a JSON-escaped `&`).
      QUERY_KEY_SEPARATOR = /[?&#]|\\u0026/

      # What ends a credential value: ASCII whitespace, `&`, `#`, `"`, `<`, `>`, a backtick, or the
      # JSON escape of `&`, `<` or `>` (the `\u` as written, the hex digits in either case).
      QUERY_VALUE_END = /[ \t\n\r\f\v&#"<>`]|\\u00(?:26|3[cCeE])/

      class << self
        # @api private
        #
        # @param uri [URI::Generic]
        #
        # @return [String]
        def uri_origin(uri)
          # Re-parsed because `unparse_uri` and `join_parsed_uri` build a plain `URI::Generic`, which
          # knows no default port, and the host downcased because hosts are case-insensitive. Without
          # both, `https://API.example.com:443` and `https://api.example.com` read as two origins, and
          # a same-origin redirect loses its credentials.
          uri = URI(uri.to_s)
          "#{uri.scheme}://#{uri.host&.downcase}#{":#{uri.port}" unless uri.port == uri.default_port}"
        end

        # @api private
        #
        # The text as the SDK prints it, in an error's default message, a raw response's `#inspect` and
        # the client's `#inspect`, which end up in logs and error trackers: every URL's userinfo and
        # every credential query value becomes {PRINTED_MASK}, wherever in the text it appears. Only
        # printed text goes through it: an error's and a raw response's `#url` stay the URL that was
        # requested, credentials included.
        #
        # With `cut`, the text is the start of a longer one, an error body kept only up to
        # {MAX_ERROR_BODY_BYTES}, so a userinfo run that reaches its end may have lost the `@` that
        # ends it: such a run is masked whole rather than printing the start of a password. A query
        # value that reaches the end is masked anyway.
        #
        # @param text [String, URI::Generic, nil]
        # @param cut [Boolean] the text may stop part-way through a URL
        #
        # @return [String, nil]
        def printable_text(text, cut: false)
          return nil if text.nil?

          redact_query_lowered(redact_userinfo(text.to_s, cut: cut), PRINTED_QUERY_KEYS_LOWERED)
        end

        # @api private
        #
        # A decoded body about to be printed, with {printable_text} applied to every string and symbol
        # in it, hash keys, hash values and array elements included, so a URL is masked before
        # anything escapes it.
        #
        # @param value [Object]
        #
        # @return [Object]
        def printable_value(value)
          case value
          in String
            printable_text(value)
          in Symbol
            # A decoded body's hash keys are symbols, which `inspect` escapes like strings. A masked one
            # stays a string: interned again, two keys that mask alike would be one symbol.
            masked = printable_text(value.to_s)
            masked == value.to_s ? value : masked
          in Hash
            # By identity, so two keys that mask to the same text are both printed.
            value.each_with_object({}.compare_by_identity) do |(key, item), shown|
              shown[printable_value(key)] = printable_value(item)
            end
          in Array
            value.map { printable_value(_1) }
          else
            value
          end
        end

        # @api private
        #
        # A URL as the SDK prints it; see {printable_text}.
        #
        # @param url [URI::Generic, nil]
        #
        # @return [String, nil]
        def printable_url(url) = printable_text(url)

        # @api private
        #
        # The text with every URL's userinfo replaced by {PRINTED_MASK}.
        #
        # It scans the text once, in linear time on hostile input such as a server's error body. A run
        # starts at every `//` (or `\/\/`), except the empty authority of `file:///`, and ends at
        # whitespace, `"`, `<`, `>`, a backtick, `?`, `#` or the end. Everything between the slashes
        # and the run's last `@` becomes the mask, so a password holding `/`, `:` or `@` is masked
        # whole; an `@` in a path masks the host with it, which prints too little rather than a
        # password.
        #
        # With `cut`, a run that reaches the end of the text is masked whole; see {printable_text}.
        #
        # @param text [String, nil]
        # @param cut [Boolean]
        #
        # @return [String, nil]
        def redact_userinfo(text, cut: false)
          text && redact_userinfo_text(text, cut)
        end

        # @api private
        #
        # The text with the value of every key in `keys` that follows a `?`, `&`, `#` or `\u0026`
        # and an `=` replaced by {PRINTED_MASK}, keys matched ignoring ASCII case only. It scans the
        # whole text, not only what looks like a URL, so a form body's credential is masked too; the
        # query is otherwise printed as it is, neither dropped nor reordered.
        #
        # @param text [String, nil]
        # @param keys [Array<String>]
        #
        # @return [String, nil]
        def redact_query(text, keys)
          # As bytes, like the text they are compared with: `==` never matches a binary string against
          # a UTF-8 one that holds a non-ASCII character, so a key such as `clé` would never be found.
          redact_query_lowered(text, keys.map { _1.downcase(:ascii).b }.uniq.reject(&:empty?))
        end

        # @api private
        #
        # {redact_query} with the keys already lowercased to bytes, as {PRINTED_QUERY_KEYS_LOWERED}
        # holds them.
        #
        # @param text [String, nil]
        # @param lowered [Array<String>]
        #
        # @return [String, nil]
        private def redact_query_lowered(text, lowered)
          return text if text.nil? || lowered.empty?

          source = text.b
          out = "".b
          index = 0
          while (found = source.index(QUERY_KEY_SEPARATOR, index))
            after = found + Regexp.last_match[0].bytesize
            key = lowered.find do |name|
              source.byteslice(after, name.bytesize)&.downcase(:ascii) == name &&
                source.getbyte(after + name.bytesize) == 61 # "="
            end
            unless key
              out << source.byteslice(index, after - index)
              index = after
              next
            end
            value_start = after + key.bytesize + 1
            value_end = source.index(QUERY_VALUE_END, value_start) || source.bytesize
            out << source.byteslice(index, value_start - index) << PRINTED_MASK
            index = value_end
          end
          out << source.byteslice(index, source.bytesize - index)
          out.force_encoding(text.encoding)
        end

        # @api private
        #
        # The text pass of {redact_userinfo}, on the text's bytes so a body that is not valid UTF-8 is
        # masked all the same.
        #
        # @param text [String]
        # @param cut [Boolean]
        #
        # @return [String]
        private def redact_userinfo_text(text, cut)
          source = text.b
          out = "".b
          index = 0
          while (found = source.index(USERINFO_RUN_START, index))
            start = found + Regexp.last_match[0].bytesize
            # `file:///` has an empty authority, so no userinfo can follow it and a stack frame keeps
            # its path; the scan resumes at the slash after the `//`. Only `file:` is exempt: after
            # any other scheme an extra slash is one a parser may skip, with the credential after it.
            if found >= 5 && source.byteslice(found - 5, 5).downcase(:ascii) == "file:" &&
               (source.getbyte(start) == 47 || source.byteslice(start, 2) == "\\/") # "/" or "\/"
              out << source.byteslice(index, start - index)
              index = start
              next
            end
            run_end = source.index(USERINFO_RUN_END, start)
            # A run the cut ended may have lost its `@`, or the part of a password after an `@` it
            # holds, so all of it is masked.
            if run_end.nil? && cut && start < source.bytesize
              out << source.byteslice(index, start - index) << PRINTED_MASK
              index = source.bytesize
              break
            end
            run_end ||= source.bytesize
            # The last `@` within the run only, so no byte is searched again for a later run.
            at = source.byteslice(start, run_end - start).rindex("@")
            out << source.byteslice(index, start - index)
            out << PRINTED_MASK << source.byteslice(start + at, run_end - start - at) if at
            out << source.byteslice(start, run_end - start) unless at
            index = run_end
          end
          out << source.byteslice(index, source.bytesize - index)
          out.force_encoding(text.encoding)
        end

        # @api private
        #
        # @param path [String, Integer]
        #
        # @return [String]
        def encode_path(path)
          path
            .to_s
            .gsub(ScalarGalaxy::Internal::Util::RFC_3986_NOT_PCHARS) do
              ERB::Util.url_encode(_1)
            end
        end

        # @api private
        #
        # Fills a path template with its encoded parameters, refusing a value that would address a
        # different endpoint than the one the method names.
        #
        # Encoding stops a value from adding `/`, `?` or `#`, but not from being a whole segment of its
        # own: `URI.join` resolves a `.` or `..` segment away, so a `..` id would send the request, with
        # the client's credentials, to the parent resource, and an empty value silently addresses the
        # parent collection. Both are refused before any request is built. The assembled path is
        # checked as well as each value, because values that pass alone can combine (`{a}{b}` with two
        # `.`s). A `%2e` spelling is not a dot segment here: `encode_path` escapes its `%`.
        #
        # @param path [String, Array<String>]
        #
        # @raise [ArgumentError]
        # @return [String]
        def interpolate_path(path)
          case path
          in String
            path
          in []
            ""
          in [String => p, *interpolations]
            encoded = interpolations.map { encode_path(_1) }
            if encoded.any?(&:empty?)
              raise ArgumentError.new(
                "A path parameter in `#{p}` is empty, which would address a different endpoint."
              )
            end

            assembled = format(p, *encoded)
            # Only the path takes part in dot-segment removal, not a query the template carries.
            segment = assembled.split(/[?#]/, 2).first.to_s.split("/").find { %w[. ..].include?(_1) }
            unless segment.nil?
              message =
                "The request path `#{assembled}` contains a #{segment.inspect} segment, which would address a different endpoint."
              raise ArgumentError.new(message)
            end
            assembled
          end
        end
      end

      class << self
        # @api private
        #
        # @param query [String, nil]
        #
        # @return [Hash{String=>Array<String>}]
        def decode_query(query)
          # Pairs split on `;` as well as `&`, empty pairs are skipped, and a key with no `=` maps to
          # `[]` rather than `[""]`, so a bare flag survives as a key without gaining a value.
          # `URI.decode_www_form` does none of those, and on Ruby 3.2 it also swaps bytes that are not
          # UTF-8 for U+FFFD, which would rewrite a query value the client re-sends.
          pairs = query.to_s.split(/[&;]/)
          decoded = {}
          pairs.each do |pair|
            key, value = pair.split("=", 2).map { unescape_query_component(_1) }
            next if key.nil?

            values = (decoded[key] ||= [])
            values << value unless value.nil?
          end
          # Callers read absent keys as "no values" (`decoded[key].empty?`), so a miss is `[]`. Frozen,
          # so an `<<` on a miss raises instead of writing into the one array every miss shares.
          decoded.default = [].freeze
          decoded
        end

        # @api private
        #
        # `+` is a space, and each run of `%XX` escapes becomes the bytes it encodes. A `%` that starts
        # no valid escape is kept as written rather than raising. The result is UTF-8 when its bytes
        # are, else it keeps the input's encoding.
        #
        # `CGI.unescape` stops decoding at a `%` in a component's last two bytes, which leaves a
        # trailing `%+` as written; that one case is kept, so no decoded value changes.
        #
        # @param component [String]
        #
        # @return [String]
        private def unescape_query_component(component)
          bytes = component.b
          kept = bytes.end_with?("%+") ? bytes.slice!(-1..) : ""
          unescaped = bytes.tr("+", " ").gsub(/(?:%\h\h)+/) { [_1.delete("%")].pack("H*") } << kept
          unescaped.force_encoding(Encoding::UTF_8)
          unescaped.valid_encoding? ? unescaped : unescaped.force_encoding(component.encoding)
        end

        # @api private
        #
        # @param query [Hash{String=>Array<String>, String, nil}, nil]
        #
        # @return [String, nil]
        def encode_query(query)
          query.to_h.empty? ? nil : URI.encode_www_form(query)
        end
      end

      class << self
        # @api private
        #
        # @param url [URI::Generic, String]
        #
        # @return [Hash{Symbol=>String, Integer, nil}]
        def parse_uri(url)
          parsed = URI::Generic.component.zip(URI.split(url)).to_h
          {**parsed, query: decode_query(parsed.fetch(:query))}
        end

        # @api private
        #
        # @param parsed [Hash{Symbol=>String, Integer, nil}] .
        #
        #   @option parsed [String, nil] :scheme
        #
        #   @option parsed [String, nil] :host
        #
        #   @option parsed [Integer, nil] :port
        #
        #   @option parsed [String, nil] :path
        #
        #   @option parsed [Hash{String=>Array<String>}] :query
        #
        # @return [URI::Generic]
        def unparse_uri(parsed)
          URI::Generic.build(**parsed, query: encode_query(parsed.fetch(:query)))
        end

        # @api private
        #
        # @param lhs [Hash{Symbol=>String, Integer, nil}] .
        #
        #   @option lhs [String, nil] :scheme
        #
        #   @option lhs [String, nil] :host
        #
        #   @option lhs [Integer, nil] :port
        #
        #   @option lhs [String, nil] :path
        #
        #   @option lhs [Hash{String=>Array<String>}] :query
        #
        # @param rhs [Hash{Symbol=>String, Integer, nil}] .
        #
        #   @option rhs [String, nil] :scheme
        #
        #   @option rhs [String, nil] :host
        #
        #   @option rhs [Integer, nil] :port
        #
        #   @option rhs [String, nil] :path
        #
        #   @option rhs [Hash{String=>Array<String>}] :query
        #
        # @return [URI::Generic]
        def join_parsed_uri(lhs, rhs)
          base_path, base_query = lhs.fetch_values(:path, :query)
          slashed = base_path.end_with?("/") ? base_path : "#{base_path}/"

          merged = {**parse_uri(rhs.fetch(:path)), **rhs.except(:path, :query)}
          parsed_path, parsed_query = merged.fetch_values(:path, :query)
          override = URI::Generic.build(**merged.slice(:scheme, :host, :port), path: parsed_path)

          joined = URI.join(URI::Generic.build(lhs.except(:path, :query)), slashed, override)
          query =
            deep_merge(
              joined.path == base_path ? base_query : {},
              parsed_query,
              rhs[:query].to_h,
              concat: true
            )

          joined.query = encode_query(query)
          joined
        end
      end

      class << self
        # @api private
        #
        # @param headers [Hash{String=>String, Integer, Array<String, Integer, nil>, nil}]
        #
        # @return [Hash{String=>String}]
        def normalized_headers(*headers)
          {}.merge(*headers.compact)
            .to_h do |key, val|
              value =
                case val
                in Array
                  val.filter_map { _1&.to_s&.strip }.join(", ")
                else
                  val&.to_s&.strip
                end
              [key.downcase, value]
            end
        end

        # @api private
        #
        # A cookie value percent-encoded the way `encodeURIComponent` encodes one, byte by byte.
        #
        # A cookie parameter is caller input, often end-user input, and the `Cookie` header gives `;`,
        # `,`, whitespace, `"` and `\` meaning: left raw, `x; sid=evil` would add a cookie of its own and
        # could stand in for the client's credential cookie.
        #
        # @param value [Object]
        #
        # @return [String]
        def encode_cookie_value(value)
          value.to_s.b.gsub(/[^A-Za-z0-9\-_.!~*'()]/n) { format("%%%02X", _1.ord) }
        end

        # @api private
        #
        # Joins `Cookie` header values into one, by cookie name: a later value replaces an earlier
        # cookie of the same name and adds the rest, in the order they first appeared.
        #
        # The client's credential cookie and an operation's cookie parameters arrive as separate
        # `cookie` headers, and a plain header merge would let the operation's replace the credential's
        # outright. Merging by name keeps both, while an operation parameter that shares the
        # credential's name still replaces that one cookie.
        #
        # @param values [Array<String, nil>]
        #
        # @return [String, nil]
        def merge_cookies(*values)
          merged = {}
          values.each do |value|
            value
              .to_s
              .split(";")
              .each do |pair|
                name = pair.split("=", 2).first.to_s.strip
                merged[name] = pair.strip unless name.empty?
              end
          end
          merged.empty? ? nil : merged.values.join("; ")
        end
      end

      # @api private
      #
      # An adapter that satisfies the IO interface required by `::IO.copy_stream`
      class ReadIOAdapter
        # @api private
        #
        # @return [Boolean, nil]
        def close? = @closing

        # @api private
        def close
          case @stream
          in Enumerator
            ScalarGalaxy::Internal::Util.close_fused!(@stream)
          in IO if close?
            @stream.close
          else
          end
        end

        # @api private
        #
        # @param max_len [Integer, nil]
        #
        # @return [String]
        private def read_enum(max_len)
          case max_len
          in nil
            @stream.to_a.join
          in Integer
            @buf << @stream.next while @buf.length < max_len
            @buf.slice!(..max_len)
          end
        rescue StopIteration
          @stream = nil
          @buf.slice!(0..)
        end

        # @api private
        #
        # @param max_len [Integer, nil]
        # @param out_string [String, nil]
        #
        # @return [String, nil]
        def read(max_len = nil, out_string = nil)
          case @stream
          in nil
            nil
          in IO | StringIO
            @stream.read(max_len, out_string)
          in Enumerator
            read = read_enum(max_len)
            case out_string
            in String
              out_string.replace(read)
            in nil
              read
            end
          end.tap(&@blk)
        end

        # @api private
        #
        # @param src [String, Pathname, StringIO, Enumerable<String>]
        # @param blk [Proc]
        #
        # @yieldparam [String]
        def initialize(src, &blk)
          @stream =
            case src
            in String
              StringIO.new(src)
            in Pathname
              @closing = true
              src.open(binmode: true)
            else
              src
            end
          @buf = String.new
          @blk = blk
        end
      end

      class << self
        # @param blk [Proc]
        #
        # @yieldparam [Enumerator::Yielder]
        # @return [Enumerable<String>]
        def writable_enum(&blk)
          Enumerator.new do |y|
            y.define_singleton_method(:write) do
              self << _1.dup
              _1.bytesize
            end

            blk.call(y)
          end
        end
      end

      # @type [Regexp]
      JSON_CONTENT = %r{^application/(?:[a-zA-Z0-9.-]+\+)?json(?!l)}i
      # @type [Regexp]
      JSONL_CONTENT = %r{^application/(:?x-(?:n|l)djson)|(:?(?:x-)?jsonl)}

      # Most bytes of a response body the SDK holds to decode it, counted after decompression.
      # @type [Integer]
      MAX_BUFFERED_BODY_BYTES = 64 * 1024 * 1024

      # Most bytes of an error response read for the error's `body`; the rest is never read.
      # @type [Integer]
      MAX_ERROR_BODY_BYTES = 64 * 1024

      # Most bytes one pending stream line or server-sent event may hold before the stream fails, so
      # a server that never ends one cannot grow the buffer without bound.
      # @type [Integer]
      MAX_PENDING_STREAM_BYTES = 64 * 1024 * 1024

      class << self
        # @api private
        #
        # @param query [Hash{Symbol=>Object}]
        #
        # @return [Hash{Symbol=>Object}]
        def encode_query_params(query)
          out = {}
          query.each { write_query_param_element!(out, _1, _2) }
          out
        end

        # @api private
        #
        # @param collection [Hash{Symbol=>Object}]
        # @param key [String]
        # @param element [Object]
        #
        # @return [nil]
        private def write_query_param_element!(collection, key, element)
          case element
          in Hash
            element.each { |name, value| write_query_param_element!(collection, "#{key}[#{name}]", value) }
          in Array
            collection[key] = element.map { _1.is_a?(Time) ? _1.iso8601 : _1.to_s }.join(",")
          in Time
            collection[key] = element.iso8601
          else
            collection[key] = element.to_s
          end
        end

        # @api private
        #
        # @param y [Enumerator::Yielder]
        # @param val [Object]
        # @param closing [Array<Proc>]
        # @param content_type [String, nil]
        private def write_multipart_content(y, val:, closing:, content_type: nil)
          content_line = "Content-Type: %s\r\n\r\n"

          case val
          in ScalarGalaxy::FilePart
            return (
              write_multipart_content(y, val: val.content, closing: closing, content_type: val.content_type)
            )
          in Pathname
            y << format(content_line, content_type || "application/octet-stream")
            io = val.open(binmode: true)
            closing << io.method(:close)
            IO.copy_stream(io, y)
          in IO
            y << format(content_line, content_type || "application/octet-stream")
            IO.copy_stream(val, y)
          in StringIO
            y << format(content_line, content_type || "application/octet-stream")
            y << val.string
          in -> { primitive?(_1) }
            y << format(content_line, content_type || "text/plain")
            y << val.to_s
          else
            y << format(content_line, content_type || "application/json")
            y << JSON.generate(val)
          end
          y << "\r\n"
        end

        # @api private
        #
        # A multipart field name escaped for its quoted `name` parameter: `"` as `%22`, a backslash
        # doubled, and every C0 control but ESC as `%XX`. A body hash can carry a caller's keys, and
        # left raw a `"` would end the quoted name early and a CR or LF would start a part header of
        # its own.
        #
        # @param name [Symbol, String]
        #
        # @return [String]
        def encode_form_name(name)
          name.to_s.gsub(/["\\\x00-\x1A\x1C-\x1F]/) { _1 == "\\" ? "\\\\" : format("%%%02X", _1.ord) }
        end

        # @api private
        #
        # @param y [Enumerator::Yielder]
        # @param boundary [String]
        # @param key [Symbol, String]
        # @param val [Object]
        # @param closing [Array<Proc>]
        private def write_multipart_chunk(y, boundary:, key:, val:, closing:)
          y << "--#{boundary}\r\n"
          y << "Content-Disposition: form-data"

          y << "; name=\"#{encode_form_name(key)}\"" unless key.nil?

          case val
          in ScalarGalaxy::FilePart unless val.filename.nil?
            filename = encode_path(val.filename)
            y << "; filename=\"#{filename}\""
          in Pathname | IO if val.respond_to?(:to_path)
            filename = encode_path(::File.basename(val.to_path))
            y << "; filename=\"#{filename}\""
          else
          end
          y << "\r\n"

          write_multipart_content(y, val: val, closing: closing)
        end

        # @api private
        #
        # https://github.com/OAI/OpenAPI-Specification/blob/main/versions/3.1.1.md#special-considerations-for-multipart-content
        #
        # @param body [Object]
        #
        # @return [Array(String, Enumerable<String>)]
        private def encode_multipart_streaming(body)
          # rubocop:disable Style/CaseEquality
          # RFC 1521 Section 7.2.1 says we should have 70 char maximum for boundary length
          boundary = SecureRandom.urlsafe_base64(46)

          closing = []
          file_input = ScalarGalaxy::Internal::Type::FileInput
          strio =
            writable_enum do |y|
              case body
              in Hash
                body.each do |key, val|
                  case val
                  in Array if val.all? { primitive?(_1) || file_input === _1 }
                    val.each do |v|
                      write_multipart_chunk(y, boundary: boundary, key: key, val: v, closing: closing)
                    end
                  else
                    write_multipart_chunk(y, boundary: boundary, key: key, val: val, closing: closing)
                  end
                end
              else
                write_multipart_chunk(y, boundary: boundary, key: nil, val: body, closing: closing)
              end
              y << "--#{boundary}--\r\n"
            end

          fused_io = fused_enum(strio) { closing.each(&:call) }
          [boundary, fused_io]
          # rubocop:enable Style/CaseEquality
        end

        # @api private
        #
        # A form body is encoded the way the query string is, through `encode_query_params`, so a list
        # follows the configured array format and an object nests as `key[name]`. A form has no file
        # parts, so a file value goes out as its contents, the way a string field would.
        #
        # @param body [Hash{Symbol=>Object}]
        #
        # @return [String]
        def encode_form(body)
          URI.encode_www_form(encode_query_params(form_field_value(body)))
        end

        # @api private
        #
        # @param value [Object]
        #
        # @return [Object]
        private def form_field_value(value)
          case value
          in Hash
            value.transform_values { form_field_value(_1) }
          in Array
            value.map { form_field_value(_1) }
          in ScalarGalaxy::FilePart
            form_field_value(value.content)
          in StringIO
            value.string
          in IO | Pathname
            value.read
          else
            value
          end
        end

        # @api private
        #
        # @param headers [Hash{String=>String}]
        # @param body [Object]
        #
        # @return [Object]
        def encode_content(headers, body)
          # rubocop:disable Style/CaseEquality
          content_type = headers["content-type"]
          case [content_type, body]
          in [ScalarGalaxy::Internal::Util::JSON_CONTENT, Hash | Array | -> { primitive?(_1) }]
            [headers, JSON.generate(body)]
          in [
               ScalarGalaxy::Internal::Util::JSONL_CONTENT,
               Enumerable
             ] unless ScalarGalaxy::Internal::Type::FileInput === body
            [headers, body.lazy.map { JSON.generate(_1) }]
          in [%r{^application/x-www-form-urlencoded}i, Hash]
            [headers, encode_form(body)]
          in [%r{^multipart/form-data}, Hash | ScalarGalaxy::Internal::Type::FileInput]
            boundary, strio = encode_multipart_streaming(body)
            headers = {**headers, "content-type" => "#{content_type}; boundary=#{boundary}"}
            [headers, strio]
          in [_, Symbol | Numeric]
            [headers, body.to_s]
          in [_, StringIO]
            [headers, body.string]
          in [_, ScalarGalaxy::FilePart]
            [headers, body.content]
          else
            [headers, body]
          end
          # rubocop:enable Style/CaseEquality
        end

        # @api private
        #
        # https://www.iana.org/assignments/character-sets/character-sets.xhtml
        #
        # @param content_type [String]
        # @param text [String]
        def force_charset!(content_type, text:)
          charset = /charset=([^;\s]+)/.match(content_type)&.captures&.first

          return unless charset

          begin
            encoding = Encoding.find(charset)
            text.force_encoding(encoding)
          rescue ArgumentError
            nil
          end
        end

        # @api private
        #
        # Reads a body into one string, holding at most `limit` bytes of it.
        #
        # The chunks are counted as they arrive, after `Net::HTTP` has inflated a `gzip` or `deflate`
        # body, so a small compressed response cannot inflate past the limit in memory. Over the limit
        # a body is either refused or, with `truncate`, cut at the limit and the rest left unread;
        # leaving the iteration early closes the connection rather than draining it.
        #
        # @param stream [Enumerable<String>]
        # @param limit [Integer]
        # @param truncate [Boolean]
        #
        # @raise [ScalarGalaxy::Errors::Error] when the body is over `limit` and `truncate` is false
        # @return [String]
        def read_body(stream, limit:, truncate: false)
          body = String.new
          stream.each do |chunk|
            room = limit - body.bytesize
            if chunk.bytesize > room
              unless truncate
                message = "The response body is larger than the #{limit}-byte limit for a buffered response."
                raise ScalarGalaxy::Errors::Error.new(message)
              end

              body << chunk.byteslice(0, room)
              break
            end
            body << chunk
          end
          body
        end

        # @api private
        #
        # Assumes each chunk in stream has `Encoding::BINARY`.
        #
        # A buffered body is held to {MAX_BUFFERED_BODY_BYTES}, whatever its type: the type is the
        # server's word, so a JSON answer labelled `text/plain` (or not labelled) must not escape the
        # limit. Only `download` lifts it, and the caller sets that from the operation's declared
        # binary model, never from the response. With `truncate_at` (an error response, read only for
        # its message) every buffered type keeps at most that many bytes.
        #
        # @param headers [Hash{String=>String}]
        # @param stream [Enumerable<String>]
        # @param suppress_error [Boolean]
        # @param truncate_at [Integer, nil]
        # @param download [Boolean] the operation returns raw bytes the caller asked for
        #
        # @raise [JSON::ParserError]
        # @raise [ScalarGalaxy::Errors::Error] when a buffered body is over the buffered-body limit
        # @return [Object]
        def decode_content(headers, stream:, suppress_error: false, truncate_at: nil, download: false)
          case (content_type = headers["content-type"])
          in ScalarGalaxy::Internal::Util::JSON_CONTENT
            json =
              if truncate_at.nil?
                read_body(stream, limit: ScalarGalaxy::Internal::Util::MAX_BUFFERED_BODY_BYTES)
              else
                read_body(stream, limit: truncate_at, truncate: true)
              end
            return nil if json.empty?

            begin
              JSON.parse(json, symbolize_names: true)
            rescue JSON::ParserError => e
              raise e unless suppress_error
              json
            end
          in ScalarGalaxy::Internal::Util::JSONL_CONTENT
            lines = decode_lines(stream)
            chain_fused(lines) do |y|
              lines.each do
                next if _1.empty?

                y << JSON.parse(_1, symbolize_names: true)
              end
            end
          in %r{^text/event-stream}
            lines = decode_lines(stream)
            decode_sse(lines)
          else
            text =
              if !truncate_at.nil?
                read_body(stream, limit: truncate_at, truncate: true)
              elsif download
                stream.to_a.join
              else
                read_body(stream, limit: ScalarGalaxy::Internal::Util::MAX_BUFFERED_BODY_BYTES)
              end
            force_charset!(content_type, text: text)
            StringIO.new(text)
          end
        end
      end

      class << self
        # @api private
        #
        # https://doc.rust-lang.org/std/iter/trait.FusedIterator.html
        #
        # @param enum [Enumerable<Object>]
        # @param external [Boolean]
        # @param close [Proc]
        #
        # @return [Enumerable<Object>]
        def fused_enum(enum, external: false, &close)
          fused = false
          iter =
            Enumerator.new do |y|
              next if fused

              fused = true
              external ? loop { y << enum.next } : enum.each(&y)
            ensure
              close&.call
              close = nil
            end

          iter.define_singleton_method(:rewind) do
            fused = true
            self
          end
          iter
        end

        # @api private
        #
        # @param enum [Enumerable<Object>, nil]
        def close_fused!(enum)
          return unless enum.is_a?(Enumerator)

          # rubocop:disable-next Lint/UnreachableLoop
          enum.rewind.each { break }
        end

        # @api private
        #
        # @param enum [Enumerable<Object>, nil]
        # @param blk [Proc]
        #
        # @yieldparam [Enumerator::Yielder]
        # @return [Enumerable<Object>]
        def chain_fused(enum, &blk)
          iter = Enumerator.new { blk.call(_1) }
          fused_enum(iter) { close_fused!(enum) }
        end
      end

      class << self
        # @api private
        #
        # Assumes Strings have been forced into having `Encoding::BINARY`.
        #
        # This decoder is responsible for reassembling lines split across multiple
        # fragments.
        #
        # A line still pending past {MAX_PENDING_STREAM_BYTES} fails the stream: the server controls
        # where lines end, and one that never ends would otherwise be buffered without bound.
        #
        # @param enum [Enumerable<String>]
        #
        # @raise [ScalarGalaxy::Errors::Error] when one line outgrows the pending-line limit
        # @return [Enumerable<String>]
        def decode_lines(enum)
          re = /(\r\n|\r|\n)/
          buffer = String.new
          cr_seen = nil

          chain_fused(enum) do |y|
            enum.each do |row|
              offset = buffer.bytesize
              buffer << row
              while (match = re.match(buffer, cr_seen&.to_i || offset))
                case [match.captures.first, cr_seen]
                in ["\r", nil]
                  cr_seen = match.end(1)
                  next
                in ["\r" | "\r\n", Integer]
                  y << buffer.slice!(..(cr_seen.pred))
                else
                  y << buffer.slice!(..(match.end(1).pred))
                end
                offset = 0
                cr_seen = nil
              end
              check_pending_stream!(buffer.bytesize)
            end

            y << buffer.slice!(..(cr_seen.pred)) unless cr_seen.nil?
            y << buffer unless buffer.empty?
          end
        end

        # @api private
        #
        # Fails a stream whose pending line or event has outgrown {MAX_PENDING_STREAM_BYTES}.
        #
        # @param bytesize [Integer]
        #
        # @raise [ScalarGalaxy::Errors::Error]
        private def check_pending_stream!(bytesize)
          limit = ScalarGalaxy::Internal::Util::MAX_PENDING_STREAM_BYTES
          return if bytesize <= limit

          raise ScalarGalaxy::Errors::Error.new(
            "A stream line or event is larger than the #{limit}-byte limit."
          )
        end

        # @api private
        #
        # https://html.spec.whatwg.org/multipage/server-sent-events.html#parsing-an-event-stream
        #
        # Assumes that `lines` has been decoded with `#decode_lines`.
        #
        # @param lines [Enumerable<String>]
        #
        # @return [Enumerable<Hash{Symbol=>Object}>]
        def decode_sse(lines)
          # rubocop:disable Metrics/BlockLength
          chain_fused(lines) do |y|
            blank = {event: nil, data: nil, id: nil, retry: nil}
            current = {}

            lines.each do |line|
              case line.sub(/\R$/, "")
              in ""
                next if current.empty?
                y << {**blank, **current}
                current = {}
              in /^:/
                next
              in /^([^:]+):\s?(.*)$/
                field, value = Regexp.last_match.captures
                case field
                in "event"
                  current.merge!(event: value)
                in "data"
                  # An event's `data` lines accumulate until a blank line, which the server may
                  # never send, so the event is held to the same limit as one line.
                  (current[:data] ||= String.new) << (value << "\n")
                  check_pending_stream!(current[:data].bytesize)
                in "id" unless value.include?("\0")
                  current.merge!(id: value)
                in "retry" if /^\d+$/ =~ value
                  current.merge!(retry: Integer(value))
                else
                end
              else
              end
            end
            # rubocop:enable Metrics/BlockLength

            y << {**blank, **current} unless current.empty?
          end
        end
      end

      # @api private
      module SorbetRuntimeSupport
        class MissingSorbetRuntimeError < ::RuntimeError
        end

        # @api private
        #
        # @return [Hash{Symbol=>Object}]
        private def sorbet_runtime_constants = @sorbet_runtime_constants ||= {}

        # @api private
        #
        # @param name [Symbol]
        def const_missing(name)
          super unless sorbet_runtime_constants.key?(name)

          unless Object.const_defined?(:T)
            message = "Trying to access a Sorbet constant #{name.inspect} without `sorbet-runtime`."
            raise MissingSorbetRuntimeError.new(message)
          end

          sorbet_runtime_constants.fetch(name).call
        end

        # @api private
        #
        # @param name [Symbol]
        #
        # @return [Boolean]
        def sorbet_constant_defined?(name) = sorbet_runtime_constants.key?(name)

        # @api private
        #
        # @param name [Symbol]
        # @param blk [Proc]
        def define_sorbet_constant!(name, &blk) = sorbet_runtime_constants.store(name, blk)

        # @api private
        #
        # @return [Object]
        def to_sorbet_type = raise NotImplementedError

        class << self
          # @api private
          #
          # @param type [ScalarGalaxy::Internal::Util::SorbetRuntimeSupport, Object]
          #
          # @return [Object]
          def to_sorbet_type(type)
            case type
            in ScalarGalaxy::Internal::Util::SorbetRuntimeSupport
              type.to_sorbet_type
            in Class | Module
              type
            in true | false
              T::Boolean
            else
              type.class
            end
          end
        end
      end

      extend ScalarGalaxy::Internal::Util::SorbetRuntimeSupport

      define_sorbet_constant!(:ParsedUri) do
        T.type_alias do
          {
            scheme: T.nilable(String),
            host: T.nilable(String),
            port: T.nilable(Integer),
            path: T.nilable(String),
            query: T::Hash[String, T::Array[String]]
          }
        end
      end

      define_sorbet_constant!(:ServerSentEvent) do
        T.type_alias do
          {
            event: T.nilable(String),
            data: T.nilable(String),
            id: T.nilable(String),
            retry: T.nilable(Integer)
          }
        end
      end
    end
  end
end
