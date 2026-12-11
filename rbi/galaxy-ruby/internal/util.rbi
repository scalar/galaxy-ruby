# typed: strong

module ScalarGalaxy
  module Internal
    # @api private
    module Util
      extend ScalarGalaxy::Internal::Util::SorbetRuntimeSupport

      # @api private
      sig { returns(Float) }
      def self.monotonic_secs
      end

      # @api private
      sig do
        params(ns: T.any(T::Module[T.anything], T::Class[T.anything])).returns(
          T::Enumerable[T.any(T::Module[T.anything], T::Class[T.anything])]
        )
      end
      def self.walk_namespaces(ns)
      end

      class << self
        # @api private
        sig { returns(String) }
        def arch
        end

        # @api private
        sig { returns(String) }
        def os
        end
      end

      class << self
        # @api private
        sig { params(input: T.anything).returns(T::Boolean) }
        def primitive?(input)
        end

        # @api private
        sig { params(input: T.any(String, T::Boolean)).returns(T.any(T::Boolean, T.anything)) }
        def coerce_boolean(input)
        end

        # @api private
        sig { params(input: T.any(String, T::Boolean)).returns(T.nilable(T::Boolean)) }
        def coerce_boolean!(input)
        end

        # @api private
        sig { params(input: T.any(String, Integer)).returns(T.any(Integer, T.anything)) }
        def coerce_integer(input)
        end

        # @api private
        sig { params(input: T.any(String, Integer, Float)).returns(T.any(Float, T.anything)) }
        def coerce_float(input)
        end

        # @api private
        sig { params(input: T.anything).returns(T.any(T::Hash[T.anything, T.anything], T.anything)) }
        def coerce_hash(input)
        end

        # @api private
        sig { params(input: T.anything).returns(T.nilable(T::Hash[T.anything, T.anything])) }
        def coerce_hash!(input)
        end
      end

      class << self
        # @api private
        sig { params(lhs: T.anything, rhs: T.anything, concat: T::Boolean).returns(T.anything) }
        private def deep_merge_lr(lhs, rhs, concat: false)
        end

        # @api private
        #
        # Recursively merge one hash with another. If the values at a given key are not
        # both hashes, just take the new value.
        sig do
          params(values: T::Array[T.anything], sentinel: T.nilable(T.anything), concat: T::Boolean).returns(
            T.anything
          )
        end
        def deep_merge(
          *values,
          # the value to return if no values are provided.
          sentinel: nil,
          # whether to merge sequences by concatenation.
          concat: false
        )
        end

        # @api private
        sig do
          params(
            data: T.any(ScalarGalaxy::Internal::AnyHash, T::Array[T.anything], T.anything),
            pick:
              T.nilable(
                T.any(
                  Symbol,
                  Integer,
                  T::Array[T.any(Symbol, Integer)],
                  T.proc.params(arg0: T.anything).returns(T.anything)
                )
              ),
            blk: T.nilable(T.proc.returns(T.anything))
          ).returns(T.nilable(T.anything))
        end
        def dig(data, pick, &blk)
        end
      end

      # https://www.rfc-editor.org/rfc/rfc3986.html#section-3.3
      RFC_3986_NOT_PCHARS = T.let(/[^A-Za-z0-9\-._~!$&'()*+,;=:@]+/, Regexp)

      PRINTED_MASK = T.let(T.unsafe(nil), String)

      COMMON_QUERY_CREDENTIAL_KEYS = T.let(T.unsafe(nil), T::Array[String])

      PRINTED_QUERY_KEYS = T.let(T.unsafe(nil), T::Array[String])

      PRINTED_QUERY_KEYS_LOWERED = T.let(T.unsafe(nil), T::Array[String])

      USERINFO_RUN_START = T.let(T.unsafe(nil), Regexp)

      USERINFO_RUN_END = T.let(T.unsafe(nil), Regexp)

      QUERY_KEY_SEPARATOR = T.let(T.unsafe(nil), Regexp)

      QUERY_VALUE_END = T.let(T.unsafe(nil), Regexp)

      class << self
        # @api private
        sig { params(uri: URI::Generic).returns(String) }
        def uri_origin(uri)
        end

        # @api private
        #
        # The text as the SDK prints it: every URL's userinfo and every credential query value masked.
        sig do
          params(text: T.nilable(T.any(String, URI::Generic)), cut: T::Boolean).returns(T.nilable(String))
        end
        def printable_text(text, cut: false)
        end

        # @api private
        #
        # A decoded body about to be printed, with `printable_text` applied to every string and symbol in
        # it; a symbol that masking changed comes back as a String.
        sig { params(value: T.anything).returns(T.anything) }
        def printable_value(value)
        end

        # @api private
        #
        # A URL as the SDK prints it; see `printable_text`.
        sig { params(url: T.nilable(URI::Generic)).returns(T.nilable(String)) }
        def printable_url(url)
        end

        # @api private
        #
        # The text with every URL's userinfo masked.
        sig { params(text: T.nilable(String), cut: T::Boolean).returns(T.nilable(String)) }
        def redact_userinfo(text, cut: false)
        end

        # @api private
        #
        # The text with the value of every credential key in `keys` masked.
        sig { params(text: T.nilable(String), keys: T::Array[String]).returns(T.nilable(String)) }
        def redact_query(text, keys)
        end

        # @api private
        sig { params(text: T.nilable(String), lowered: T::Array[String]).returns(T.nilable(String)) }
        private def redact_query_lowered(text, lowered)
        end

        # @api private
        sig { params(text: String, cut: T::Boolean).returns(String) }
        private def redact_userinfo_text(text, cut)
        end

        # @api private
        sig { params(path: T.any(String, Integer)).returns(String) }
        def encode_path(path)
        end

        # @api private
        #
        # Fills a path template with its encoded parameters, refusing an empty value
        # and a `.` or `..` segment.
        sig { params(path: T.any(String, T::Array[String])).returns(String) }
        def interpolate_path(path)
        end
      end

      class << self
        # @api private
        sig { params(query: T.nilable(String)).returns(T::Hash[String, T::Array[String]]) }
        def decode_query(query)
        end

        # @api private
        sig { params(component: String).returns(String) }
        private def unescape_query_component(component)
        end

        # @api private
        sig do
          params(query: T.nilable(T::Hash[String, T.nilable(T.any(T::Array[String], String))])).returns(
            T.nilable(String)
          )
        end
        def encode_query(query)
        end
      end

      ParsedUri =
        T.type_alias do
          {
            scheme: T.nilable(String),
            host: T.nilable(String),
            port: T.nilable(Integer),
            path: T.nilable(String),
            query: T::Hash[String, T::Array[String]]
          }
        end

      class << self
        # @api private
        sig do
          params(url: T.any(URI::Generic, String)).returns(
            ScalarGalaxy::Internal::Util::ParsedUri
          )
        end
        def parse_uri(url)
        end

        # @api private
        sig do
          params(parsed: ScalarGalaxy::Internal::Util::ParsedUri).returns(URI::Generic)
        end
        def unparse_uri(parsed)
        end

        # @api private
        sig do
          params(
            lhs: ScalarGalaxy::Internal::Util::ParsedUri,
            rhs: ScalarGalaxy::Internal::Util::ParsedUri
          ).returns(URI::Generic)
        end
        def join_parsed_uri(lhs, rhs)
        end
      end

      class << self
        # @api private
        sig do
          params(
            headers:
              T::Hash[String, T.nilable(T.any(String, Integer, T::Array[T.nilable(T.any(String, Integer))]))]
          ).returns(T::Hash[String, String])
        end
        def normalized_headers(*headers)
        end

        # @api private
        #
        # A cookie value percent-encoded the way `encodeURIComponent` encodes one.
        sig { params(value: T.anything).returns(String) }
        def encode_cookie_value(value)
        end

        # @api private
        #
        # Joins `Cookie` header values into one, a later cookie replacing an earlier
        # one of the same name.
        sig { params(values: T.nilable(String)).returns(T.nilable(String)) }
        def merge_cookies(*values)
        end
      end

      # @api private
      #
      # An adapter that satisfies the IO interface required by `::IO.copy_stream`
      class ReadIOAdapter
        # @api private
        sig { returns(T.nilable(T::Boolean)) }
        def close?
        end

        # @api private
        sig { void }
        def close
        end

        # @api private
        sig { params(max_len: T.nilable(Integer)).returns(String) }
        private def read_enum(max_len)
        end

        # @api private
        sig { params(max_len: T.nilable(Integer), out_string: T.nilable(String)).returns(T.nilable(String)) }
        def read(max_len = nil, out_string = nil)
        end

        # @api private
        sig do
          params(
            src: T.any(String, Pathname, StringIO, T::Enumerable[String]),
            blk: T.proc.params(arg0: String).void
          ).returns(T.attached_class)
        end
        def self.new(src, &blk)
        end
      end

      class << self
        sig { params(blk: T.proc.params(y: Enumerator::Yielder).void).returns(T::Enumerable[String]) }
        def writable_enum(&blk)
        end
      end

      JSON_CONTENT = T.let(%r{^application/(?:[a-zA-Z0-9.-]+\+)?json(?!l)}, Regexp)
      JSONL_CONTENT = T.let(%r{^application/(:?x-(?:n|l)djson)|(:?(?:x-)?jsonl)}, Regexp)

      # Most bytes of a response body the SDK holds to decode it, counted after
      # decompression.
      MAX_BUFFERED_BODY_BYTES = T.let(64 * 1024 * 1024, Integer)

      # Most bytes of an error response read for the error's `body`.
      MAX_ERROR_BODY_BYTES = T.let(64 * 1024, Integer)

      # Most bytes one pending stream line or server-sent event may hold.
      MAX_PENDING_STREAM_BYTES = T.let(64 * 1024 * 1024, Integer)

      class << self
        # @api private
        sig do
          params(query: ScalarGalaxy::Internal::AnyHash).returns(
            ScalarGalaxy::Internal::AnyHash
          )
        end
        def encode_query_params(query)
        end

        # @api private
        sig do
          params(
            collection: ScalarGalaxy::Internal::AnyHash,
            key: String,
            element: T.anything
          ).void
        end
        private def write_query_param_element!(collection, key, element)
        end

        # @api private
        #
        # A multipart field name escaped for its quoted `name` parameter.
        sig { params(name: T.any(Symbol, String)).returns(String) }
        def encode_form_name(name)
        end

        # @api private
        sig do
          params(
            y: Enumerator::Yielder,
            val: T.anything,
            closing: T::Array[T.proc.void],
            content_type: T.nilable(String)
          ).void
        end
        private def write_multipart_content(y, val:, closing:, content_type: nil)
        end

        # @api private
        sig do
          params(
            y: Enumerator::Yielder,
            boundary: String,
            key: T.any(Symbol, String),
            val: T.anything,
            closing: T::Array[T.proc.void]
          ).void
        end
        private def write_multipart_chunk(y, boundary:, key:, val:, closing:)
        end

        # @api private
        #
        # https://github.com/OAI/OpenAPI-Specification/blob/main/versions/3.1.1.md#special-considerations-for-multipart-content
        sig { params(body: T.anything).returns([String, T::Enumerable[String]]) }
        private def encode_multipart_streaming(body)
        end

        # @api private
        #
        # A form body, encoded the way the query string is.
        sig { params(body: ScalarGalaxy::Internal::AnyHash).returns(String) }
        def encode_form(body)
        end

        # @api private
        sig { params(value: T.anything).returns(T.anything) }
        private def form_field_value(value)
        end

        # @api private
        sig { params(headers: T::Hash[String, String], body: T.anything).returns(T.anything) }
        def encode_content(headers, body)
        end

        # @api private
        #
        # https://www.iana.org/assignments/character-sets/character-sets.xhtml
        sig { params(content_type: String, text: String).void }
        def force_charset!(content_type, text:)
        end

        # @api private
        #
        # Reads a body into one string, holding at most `limit` bytes of it.
        sig { params(stream: T::Enumerable[String], limit: Integer, truncate: T::Boolean).returns(String) }
        def read_body(stream, limit:, truncate: false)
        end

        # @api private
        #
        # Assumes each chunk in stream has `Encoding::BINARY`.
        sig do
          params(
            headers: T::Hash[String, String],
            stream: T::Enumerable[String],
            suppress_error: T::Boolean,
            truncate_at: T.nilable(Integer),
            download: T::Boolean
          ).returns(T.anything)
        end
        def decode_content(headers, stream:, suppress_error: false, truncate_at: nil, download: false)
        end
      end

      class << self
        # @api private
        #
        # https://doc.rust-lang.org/std/iter/trait.FusedIterator.html
        sig do
          params(enum: T::Enumerable[T.anything], external: T::Boolean, close: T.proc.void).returns(
            T::Enumerable[T.anything]
          )
        end
        def fused_enum(enum, external: false, &close)
        end

        # @api private
        sig { params(enum: T.nilable(T::Enumerable[T.anything])).void }
        def close_fused!(enum)
        end

        # @api private
        sig do
          params(
            enum: T.nilable(T::Enumerable[T.anything]),
            blk: T.proc.params(arg0: Enumerator::Yielder).void
          ).returns(T::Enumerable[T.anything])
        end
        def chain_fused(enum, &blk)
        end
      end

      ServerSentEvent =
        T.type_alias do
          {
            event: T.nilable(String),
            data: T.nilable(String),
            id: T.nilable(String),
            retry: T.nilable(Integer)
          }
        end

      class << self
        # @api private
        #
        # Assumes Strings have been forced into having `Encoding::BINARY`.
        #
        # This decoder is responsible for reassembling lines split across multiple
        # fragments.
        sig { params(enum: T::Enumerable[String]).returns(T::Enumerable[String]) }
        def decode_lines(enum)
        end

        # @api private
        #
        # Fails a stream whose pending line or event has outgrown
        # `MAX_PENDING_STREAM_BYTES`.
        sig { params(bytesize: Integer).void }
        private def check_pending_stream!(bytesize)
        end

        # @api private
        #
        # https://html.spec.whatwg.org/multipage/server-sent-events.html#parsing-an-event-stream
        #
        # Assumes that `lines` has been decoded with `#decode_lines`.
        sig do
          params(lines: T::Enumerable[String]).returns(
            T::Enumerable[ScalarGalaxy::Internal::Util::ServerSentEvent]
          )
        end
        def decode_sse(lines)
        end
      end

      # @api private
      module SorbetRuntimeSupport
        class MissingSorbetRuntimeError < ::RuntimeError
        end

        # @api private
        sig { returns(T::Hash[Symbol, T.anything]) }
        private def sorbet_runtime_constants
        end

        # @api private
        sig { params(name: Symbol).void }
        def const_missing(name)
        end

        # @api private
        sig { params(name: Symbol).returns(T::Boolean) }
        def sorbet_constant_defined?(name)
        end

        # @api private
        sig { params(name: Symbol, blk: T.proc.returns(T.anything)).void }
        def define_sorbet_constant!(name, &blk)
        end

        # @api private
        sig { returns(T.anything) }
        def to_sorbet_type
        end

        class << self
          # @api private
          sig do
            params(
              type: T.any(ScalarGalaxy::Internal::Util::SorbetRuntimeSupport, T.anything)
            ).returns(T.anything)
          end
          def to_sorbet_type(type)
          end
        end
      end
    end
  end
end
