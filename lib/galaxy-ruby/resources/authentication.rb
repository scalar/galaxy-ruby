# frozen_string_literal: true

module ScalarGalaxy
  module Resources
    # Some endpoints are public, but some require authentication. We provide all the
    # required endpoints to create an account and authorize yourself.
    class Authentication
      # Yeah, this is the boring security stuff. Just get your super secret token and
      # move on.
      #
      # @overload create_token(email:, password:, request_options: {})
      #
      # @param email [String]
      # @param password [String]
      # @param request_options [ScalarGalaxy::RequestOptions, Hash{Symbol=>Object}, nil]
      #
      # @return [ScalarGalaxy::Models::AuthenticationCreateTokenResponse]
      #
      # @see ScalarGalaxy::Models::AuthenticationCreateTokenParams
      def create_token(params)
        parsed, options = ScalarGalaxy::AuthenticationCreateTokenParams.dump_request(params)
        @client.request(
          method: :post,
          path: "auth/token",
          body: parsed,
          model: ScalarGalaxy::Models::AuthenticationCreateTokenResponse,
          options: options
        )
      end

      # Time to create a user account, eh?
      #
      # @overload create_user(email:, password:, name: nil, request_options: {})
      #
      # @param email [String]
      # @param password [String]
      # @param name [String]
      # @param request_options [ScalarGalaxy::RequestOptions, Hash{Symbol=>Object}, nil]
      #
      # @return [ScalarGalaxy::Models::User]
      #
      # @see ScalarGalaxy::Models::AuthenticationCreateUserParams
      def create_user(params)
        parsed, options = ScalarGalaxy::AuthenticationCreateUserParams.dump_request(params)
        @client.request(
          method: :post,
          path: "user/signup",
          body: parsed,
          model: ScalarGalaxy::User,
          options: options
        )
      end

      # Find yourself they say. That's what you can do here.
      #
      # @overload list_me(request_options: {})
      #
      # @param request_options [ScalarGalaxy::RequestOptions, Hash{Symbol=>Object}, nil]
      #
      # @return [ScalarGalaxy::Models::User]
      #
      # @see ScalarGalaxy::Models::AuthenticationListMeParams
      def list_me(params = {})
        @client.request(
          method: :get,
          path: "me",
          model: ScalarGalaxy::User,
          options: params[:request_options]
        )
      end

      # This resource's methods that send a request, each returning a
      # {ScalarGalaxy::Internal::RawResponse} that carries the HTTP status, headers and
      # URL. Call `parse` on it for the value the ordinary method returns.
      #
      # @return [ScalarGalaxy::Resources::Authentication::WithRawResponse]
      def with_raw_response
        @with_raw_response ||=
          ScalarGalaxy::Resources::Authentication::WithRawResponse.new(client: @client.raw_response_client)
      end

      # @api private
      #
      # @param client [ScalarGalaxy::Client]
      def initialize(client:)
        @client = client
      end

      # The methods of {ScalarGalaxy::Resources::Authentication} that send a request,
      # each returning a {ScalarGalaxy::Internal::RawResponse} that carries the HTTP
      # status and headers. Call `parse` on it for the value the ordinary method
      # returns.
      class WithRawResponse
        # @see ScalarGalaxy::Resources::Authentication#create_token
        #
        # @return [ScalarGalaxy::Internal::RawResponse<ScalarGalaxy::Models::AuthenticationCreateTokenResponse>]
        def create_token(...) = @_target.create_token(...)

        # @see ScalarGalaxy::Resources::Authentication#create_user
        #
        # @return [ScalarGalaxy::Internal::RawResponse<ScalarGalaxy::Models::User>]
        def create_user(...) = @_target.create_user(...)

        # @see ScalarGalaxy::Resources::Authentication#list_me
        #
        # @return [ScalarGalaxy::Internal::RawResponse<ScalarGalaxy::Models::User>]
        def list_me(...) = @_target.list_me(...)

        # @api private
        #
        # @param client [ScalarGalaxy::Client] a client whose requests return a raw response.
        def initialize(client:)
          @_target = ScalarGalaxy::Resources::Authentication.new(client: client)
        end
      end
    end
  end
end
