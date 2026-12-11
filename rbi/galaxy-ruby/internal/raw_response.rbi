# typed: strong

module ScalarGalaxy
  module Internal
    # The HTTP response a `client.with_raw_response` method returns: the status and
    # headers the server sent, and `parse` for the value the ordinary method
    # returns.
    class RawResponse
      Elem = type_member(:out)

      sig { returns(Integer) }
      attr_reader :status

      # Response headers, keyed by lowercase name.
      sig { returns(T::Hash[String, String]) }
      attr_reader :headers

      # The URL the response came from: the last one requested when the server
      # redirected. It is the URL as sent, so a query-carried credential and a
      # `user:password@` part of the base URL are in it; `#inspect` masks both.
      sig { returns(URI::Generic) }
      attr_reader :url

      # @api private
      sig do
        params(
          status: Integer,
          headers: T::Hash[String, String],
          url: URI::Generic,
          parse: T.proc.returns(T.anything)
        ).returns(T.attached_class)
      end
      def self.new(status:, headers:, url:, &parse)
      end

      # Decodes the body into what the ordinary method returns: a model, a page, a
      # stream, or `nil`. The value is built once and returned again on every
      # later call.
      sig { returns(Elem) }
      def parse
      end

      # @api private
      sig { returns(String) }
      def inspect
      end
    end
  end
end
