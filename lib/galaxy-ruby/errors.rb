# frozen_string_literal: true

module ScalarGalaxy
  module Errors
    class Error < StandardError
      # @!attribute cause
      #
      #   @return [StandardError, nil]
    end

    class ConversionError < ScalarGalaxy::Errors::Error
      # @return [StandardError, nil]
      def cause = @cause.nil? ? super : @cause

      # @api private
      #
      # @param on [Class<StandardError>]
      # @param method [Symbol]
      # @param target [Object]
      # @param value [Object]
      # @param cause [StandardError, nil]
      def initialize(on:, method:, target:, value:, cause: nil)
        cls = on.name.split("::").last

        message = [
          "Failed to parse #{cls}.#{method} from #{value.class} to #{target.inspect}.",
          "To get the unparsed API response, use #{cls}[#{method.inspect}].",
          cause && "Cause: #{cause.message}"
        ].filter(&:itself).join(" ")

        @cause = cause
        super(message)
      end
    end

    class APIError < ScalarGalaxy::Errors::Error
      # @return [URI::Generic]
      attr_accessor :url

      # @return [Integer, nil]
      attr_accessor :status

      # @return [Hash{String=>String}, nil]
      attr_accessor :headers

      # @return [Object, nil]
      attr_accessor :body

      # Request identifier exposed by common API response headers, matched case-insensitively.
      # @return [String, nil]
      def request_id
        response_header("x-request-id") || response_header("request-id") ||
          response_header("x-correlation-id")
      end

      # Parsed RFC 7807 body for application/problem+json responses, preserving extension fields.
      # Non-object bodies and other media types are not treated as Problem Details.
      # @return [Hash{String, Symbol=>Object}, nil]
      def problem_details
        media_type = response_header("content-type").to_s.split(";", 2).first.to_s.strip.downcase
        @body if media_type == "application/problem+json" && @body.is_a?(Hash)
      end

      # Header maps supplied directly by callers need not use the transport's lowercase spelling.
      # @param name [String]
      # @return [String, nil]
      private def response_header(name)
        @headers&.find { |key, _| key.to_s.downcase == name }&.last
      end

      # @api private
      #
      # @param url [URI::Generic]
      # @param status [Integer, nil]
      # @param headers [Hash{String=>String}, nil]
      # @param body [Object, nil]
      # @param request [nil]
      # @param response [nil]
      # @param message [String, nil]
      def initialize(url:, status: nil, headers: nil, body: nil, request: nil, response: nil, message: nil)
        @url = url
        @status = status
        @headers = headers
        @body = body
        @request = request
        @response = response
        super(message)
      end
    end

    class APIConnectionError < ScalarGalaxy::Errors::APIError
      # @!attribute status
      #
      #   @return [nil]

      # @!attribute body
      #
      #   @return [nil]

      # @api private
      #
      # @param url [URI::Generic]
      # @param status [nil]
      # @param headers [Hash{String=>String}, nil]
      # @param body [nil]
      # @param request [nil]
      # @param response [nil]
      # @param message [String, nil]
      def initialize(
        url:,
        status: nil,
        headers: nil,
        body: nil,
        request: nil,
        response: nil,
        message: "Connection error."
      )
        super
      end
    end

    class APITimeoutError < ScalarGalaxy::Errors::APIConnectionError
      # @api private
      #
      # @param url [URI::Generic]
      # @param status [nil]
      # @param headers [Hash{String=>String}, nil]
      # @param body [nil]
      # @param request [nil]
      # @param response [nil]
      # @param message [String, nil]
      def initialize(
        url:,
        status: nil,
        headers: nil,
        body: nil,
        request: nil,
        response: nil,
        message: "Request timed out."
      )
        super
      end
    end

    class APIStatusError < ScalarGalaxy::Errors::APIError
      # @api private
      #
      # @param url [URI::Generic]
      # @param status [Integer]
      # @param headers [Hash{String=>String}, nil]
      # @param body [Object, nil]
      # @param request [nil]
      # @param response [nil]
      # @param message [String, nil]
      #
      # @return [self]
      def self.for(url:, status:, headers:, body:, request:, response:, message: nil)
        kwargs = {
          url: url,
          status: status,
          headers: headers,
          body: body,
          request: request,
          response: response,
          message: message
        }

        case status
        in 400
          ScalarGalaxy::Errors::BadRequestError.new(**kwargs)
        in 401
          ScalarGalaxy::Errors::AuthenticationError.new(**kwargs)
        in 403
          ScalarGalaxy::Errors::PermissionDeniedError.new(**kwargs)
        in 404
          ScalarGalaxy::Errors::NotFoundError.new(**kwargs)
        in 409
          ScalarGalaxy::Errors::ConflictError.new(**kwargs)
        in 422
          ScalarGalaxy::Errors::UnprocessableEntityError.new(**kwargs)
        in 429
          ScalarGalaxy::Errors::RateLimitError.new(**kwargs)
        in 500.. then
          ScalarGalaxy::Errors::InternalServerError.new(**kwargs)
        else
          ScalarGalaxy::Errors::APIStatusError.new(**kwargs)
        end
      end

      # @!parse
      #   # @return [Integer]
      #   attr_accessor :status

      # @api private
      #
      # @param url [URI::Generic]
      # @param status [Integer]
      # @param headers [Hash{String=>String}, nil]
      # @param body [Object, nil]
      # @param request [nil]
      # @param response [nil]
      # @param message [String, nil]
      def initialize(url:, status:, headers:, body:, request:, response:, message: nil)
        # The message is printed, so every URL in it, the request's and any the body echoes, shows
        # without its credentials; `#url` and `#body` keep them. Each part is masked before `inspect`
        # writes it, never the inspected text: `inspect` doubles every backslash, which would hide a
        # JSON-escaped `https:\/\/user:pass@`, and spells a newline `\n`, which would let a run read
        # past the line that ended it.
        #
        # A string body as long as `MAX_ERROR_BODY_BYTES` is taken as cut: the SDK keeps only that
        # much of an error body, and one the cut left unparseable stays the raw text, printed whole.
        # Its last URL may stop before the `@` that ends its userinfo, so that run is masked whole; a
        # body exactly that long and not cut only has a trailing run masked that needed none.
        unless message
          util = ScalarGalaxy::Internal::Util
          shown =
            if body.is_a?(String) && body.bytesize >= util::MAX_ERROR_BODY_BYTES
              util.printable_text(body, cut: true)
            else
              util.printable_value(body)
            end
          message = {url: util.printable_url(url), status: status, body: shown}.to_s
        end
        super(
          url: url,
          status: status,
          headers: headers,
          body: body,
          request: request,
          response: response,
          message: message&.to_s
        )
      end
    end

    class BadRequestError < ScalarGalaxy::Errors::APIStatusError
      HTTP_STATUS = 400
    end

    class AuthenticationError < ScalarGalaxy::Errors::APIStatusError
      HTTP_STATUS = 401
    end

    class PermissionDeniedError < ScalarGalaxy::Errors::APIStatusError
      HTTP_STATUS = 403
    end

    class NotFoundError < ScalarGalaxy::Errors::APIStatusError
      HTTP_STATUS = 404
    end

    class ConflictError < ScalarGalaxy::Errors::APIStatusError
      HTTP_STATUS = 409
    end

    class UnprocessableEntityError < ScalarGalaxy::Errors::APIStatusError
      HTTP_STATUS = 422
    end

    class RateLimitError < ScalarGalaxy::Errors::APIStatusError
      HTTP_STATUS = 429
    end

    class InternalServerError < ScalarGalaxy::Errors::APIStatusError
      HTTP_STATUS = (500..)
    end

    # Raised by SDKs that verify webhook signatures through the `standardwebhooks` gem when that gem
    # is not installed. This SDK verifies them with the standard library and never raises it; the
    # class is declared so code that rescues or names it keeps working.
    class MissingDependencyError < ScalarGalaxy::Errors::Error
      # @api private
      #
      # @param gem_name [String]
      # @param feature [String]
      def initialize(gem_name:, feature:)
        message = [
          "The '#{gem_name}' gem is required to use #{feature}.",
          "Install it with: gem install #{gem_name}",
          "Or add it to your Gemfile: gem '#{gem_name}'"
        ].join("\n")
        super(message)
      end
    end
  end
end
