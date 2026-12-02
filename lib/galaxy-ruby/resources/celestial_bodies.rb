# frozen_string_literal: true

module ScalarGalaxy
  module Resources
    # Celestial bodies are the planets and satellites in the Scalar Galaxy.
    class CelestialBodies
      # Stars, moons, comets, the occasional rogue asteroid — if it glows or drifts
      # through the void, you can add it here.
      #
      # @overload create(celestial_body:, request_options: {})
      #
      # @param celestial_body [ScalarGalaxy::Models::PlanetParam, ScalarGalaxy::Models::CelestialBodyParam::Satellite]
      # @param request_options [ScalarGalaxy::RequestOptions, Hash{Symbol=>Object}, nil]
      #
      # @return [ScalarGalaxy::Models::Planet, ScalarGalaxy::Models::CelestialBody::Satellite]
      #
      # @see ScalarGalaxy::Models::CelestialBodyCreateParams
      def create(params)
        parsed, options = ScalarGalaxy::CelestialBodyCreateParams.dump_request(params)
        @client.request(
          method: :post,
          path: "celestial-bodies",
          body: parsed[:celestial_body],
          model: ScalarGalaxy::CelestialBody,
          options: options
        )
      end

      # This resource's methods that send a request, each returning a
      # {ScalarGalaxy::Internal::RawResponse} that carries the HTTP status, headers and
      # URL. Call `parse` on it for the value the ordinary method returns.
      #
      # @return [ScalarGalaxy::Resources::CelestialBodies::WithRawResponse]
      def with_raw_response
        @with_raw_response ||=
          ScalarGalaxy::Resources::CelestialBodies::WithRawResponse.new(client: @client.raw_response_client)
      end

      # @api private
      #
      # @param client [ScalarGalaxy::Client]
      def initialize(client:)
        @client = client
      end

      # The methods of {ScalarGalaxy::Resources::CelestialBodies} that send a request,
      # each returning a {ScalarGalaxy::Internal::RawResponse} that carries the HTTP
      # status and headers. Call `parse` on it for the value the ordinary method
      # returns.
      class WithRawResponse
        # @see ScalarGalaxy::Resources::CelestialBodies#create
        #
        # @return [ScalarGalaxy::Internal::RawResponse<ScalarGalaxy::Models::Planet, ScalarGalaxy::Models::CelestialBody::Satellite>]
        def create(...) = @_target.create(...)

        # @api private
        #
        # @param client [ScalarGalaxy::Client] a client whose requests return a raw response.
        def initialize(client:)
          @_target = ScalarGalaxy::Resources::CelestialBodies.new(client: client)
        end
      end
    end
  end
end
