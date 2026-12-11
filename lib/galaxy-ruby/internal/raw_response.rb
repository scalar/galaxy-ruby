# frozen_string_literal: true

module ScalarGalaxy
  module Internal
    # @generic Elem
    #
    # The HTTP response a `client.with_raw_response` method returns: the status and
    # headers the server sent, and {#parse} for the value the ordinary method
    # returns.
    #
    # @example
    #   response = client.with_raw_response.resource.method
    #   response.status
    #   response.headers["x-request-id"]
    #   response.url
    #   result = response.parse
    class RawResponse
      # @return [Integer]
      attr_reader :status

      # Response headers, keyed by lowercase name.
      #
      # @return [Hash{String=>String}]
      attr_reader :headers

      # The URL the response came from: the last one requested when the server redirected. It is the
      # URL as sent, so a query-carried credential and a `user:password@` part of the base URL are
      # in it; `#inspect` masks both.
      #
      # @return [URI::Generic]
      attr_reader :url

      # @api private
      #
      # @param status [Integer]
      # @param headers [Hash{String=>String}]
      # @param url [URI::Generic]
      # @param parse [Proc] builds the ordinary method's return value from the
      #   body the transport already read.
      def initialize(status:, headers:, url:, &parse)
        @status = status
        @headers = headers
        @url = url
        @parse = parse
        @parsed = false
      end

      # Decodes the body into what the ordinary method returns: a model, a page, a
      # stream, or `nil`. The value is built once and returned again on every
      # later call, so a page or stream is never decoded twice.
      #
      # @return [generic<Elem>]
      def parse
        # Memoized with a flag rather than `||=`, since a `nil` or `false` result
        # is a value too.
        unless @parsed
          @value = @parse.call
          @parsed = true
        end
        @value
      end

      # @api private
      #
      # @return [String]
      def inspect
        # Printed, so the URL shows without its credentials; `#url` keeps them.
        url = ScalarGalaxy::Internal::Util.printable_url(@url)
        "#<#{self.class}:0x#{object_id.to_s(16)} status=#{@status} url=#{url}>"
      end
    end
  end
end
