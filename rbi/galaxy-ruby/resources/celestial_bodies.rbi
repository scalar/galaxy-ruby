# typed: strong

module ScalarGalaxy
  module Resources
    # Celestial bodies are the planets and satellites in the Scalar Galaxy.
    class CelestialBodies
      # Stars, moons, comets, the occasional rogue asteroid — if it glows or drifts
      # through the void, you can add it here.
      sig do
        params(
          celestial_body:
            T.any(
              ScalarGalaxy::PlanetParam::OrHash,
              ScalarGalaxy::CelestialBodyParam::Satellite::OrHash
            ),
          request_options: ScalarGalaxy::RequestOptions::OrHash
        ).returns(ScalarGalaxy::CelestialBody::Variants)
      end
      def create(celestial_body:, request_options: {})
      end

      # This resource's methods that send a request, each returning a
      # {ScalarGalaxy::Internal::RawResponse} that carries the HTTP status, headers and
      # URL. Call `parse` on it for the value the ordinary method returns.
      sig { returns(ScalarGalaxy::Resources::CelestialBodies::WithRawResponse) }
      def with_raw_response
      end

      # @api private
      sig { params(client: ScalarGalaxy::Client).returns(T.attached_class) }
      def self.new(client:)
      end

      # The methods of {ScalarGalaxy::Resources::CelestialBodies} that send a request,
      # each returning a {ScalarGalaxy::Internal::RawResponse} that carries the HTTP
      # status and headers. Call `parse` on it for the value the ordinary method
      # returns.
      class WithRawResponse
        # See {ScalarGalaxy::Resources::CelestialBodies#create}.
        sig do
          params(
            celestial_body:
              T.any(
                ScalarGalaxy::PlanetParam::OrHash,
                ScalarGalaxy::CelestialBodyParam::Satellite::OrHash
              ),
            request_options: ScalarGalaxy::RequestOptions::OrHash
          ).returns(
            ScalarGalaxy::Internal::RawResponse[ScalarGalaxy::CelestialBody::Variants]
          )
        end
        def create(celestial_body:, request_options: {})
        end

        # @api private
        sig { params(client: ScalarGalaxy::Client).returns(T.attached_class) }
        def self.new(client:)
        end
      end
    end
  end
end
