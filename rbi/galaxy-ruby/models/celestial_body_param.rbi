# typed: strong

module ScalarGalaxy
  module Models
    # A celestial body which can be either a planet or a satellite
    module CelestialBodyParam
      extend ScalarGalaxy::Internal::Type::Union

      Variants =
        T.type_alias do
          T.any(
            ScalarGalaxy::PlanetParam,
            ScalarGalaxy::CelestialBodyParam::Satellite
          )
        end

      class Satellite < ScalarGalaxy::Internal::Type::BaseModel
        OrHash =
          T.type_alias do
            T.any(
              ScalarGalaxy::CelestialBodyParam::Satellite,
              ScalarGalaxy::Internal::AnyHash
            )
          end

        sig { returns(String) }
        attr_accessor :name

        sig { returns(T.nilable(String)) }
        attr_accessor :description

        # Diameter in kilometers
        sig { returns(T.nilable(Float)) }
        attr_reader :diameter

        sig { params(diameter: Float).void }
        attr_writer :diameter

        sig do
          returns(T.nilable(ScalarGalaxy::CelestialBodyParam::Satellite::Orbit))
        end
        attr_reader :orbit

        sig do
          params(
            orbit: ScalarGalaxy::CelestialBodyParam::Satellite::Orbit::OrHash
          ).void
        end
        attr_writer :orbit

        sig do
          returns(
            T.nilable(
              ScalarGalaxy::CelestialBodyParam::Satellite::Type::OrSymbol
            )
          )
        end
        attr_reader :type

        sig do
          params(
            type: ScalarGalaxy::CelestialBodyParam::Satellite::Type::OrSymbol
          ).void
        end
        attr_writer :type

        sig do
          params(
            name: String,
            description: T.nilable(String),
            diameter: Float,
            orbit: ScalarGalaxy::CelestialBodyParam::Satellite::Orbit::OrHash,
            type: ScalarGalaxy::CelestialBodyParam::Satellite::Type::OrSymbol
          ).returns(T.attached_class)
        end
        def self.new(
          name:,
          description: nil,
          # Diameter in kilometers
          diameter: nil,
          orbit: nil,
          type: nil
        )
        end

        sig do
          override.returns(
            {
              name: String,
              description: T.nilable(String),
              diameter: Float,
              orbit: ScalarGalaxy::CelestialBodyParam::Satellite::Orbit,
              type: ScalarGalaxy::CelestialBodyParam::Satellite::Type::OrSymbol
            }
          )
        end
        def to_hash
        end

        class Orbit < ScalarGalaxy::Internal::Type::BaseModel
          OrHash =
            T.type_alias do
              T.any(
                ScalarGalaxy::CelestialBodyParam::Satellite::Orbit,
                ScalarGalaxy::Internal::AnyHash
              )
            end

          # Average distance from the planet in kilometers
          sig { returns(T.nilable(Float)) }
          attr_reader :distance

          sig { params(distance: Float).void }
          attr_writer :distance

          # Orbital period in Earth days
          sig { returns(T.nilable(Float)) }
          attr_reader :orbital_period

          sig { params(orbital_period: Float).void }
          attr_writer :orbital_period

          # A planet in the Scalar Galaxy
          sig { returns(T.nilable(ScalarGalaxy::PlanetParam)) }
          attr_reader :planet

          sig { params(planet: ScalarGalaxy::PlanetParam::OrHash).void }
          attr_writer :planet

          sig do
            params(
              distance: Float,
              orbital_period: Float,
              planet: ScalarGalaxy::PlanetParam::OrHash
            ).returns(T.attached_class)
          end
          def self.new(
            # Average distance from the planet in kilometers
            distance: nil,
            # Orbital period in Earth days
            orbital_period: nil,
            # A planet in the Scalar Galaxy
            planet: nil
          )
          end

          sig do
            override.returns(
              {
                distance: Float,
                orbital_period: Float,
                planet: ScalarGalaxy::PlanetParam
              }
            )
          end
          def to_hash
          end
        end

        module Type
          extend ScalarGalaxy::Internal::Type::Enum

          TaggedSymbol =
            T.type_alias do
              T.all(Symbol, ScalarGalaxy::CelestialBodyParam::Satellite::Type)
            end
          OrSymbol = T.type_alias { T.any(Symbol, String) }

          MOON =
            T.let(
              :moon,
              ScalarGalaxy::CelestialBodyParam::Satellite::Type::TaggedSymbol
            )
          ASTEROID =
            T.let(
              :asteroid,
              ScalarGalaxy::CelestialBodyParam::Satellite::Type::TaggedSymbol
            )
          COMET =
            T.let(
              :comet,
              ScalarGalaxy::CelestialBodyParam::Satellite::Type::TaggedSymbol
            )

          sig do
            override.returns(
              T::Array[
                ScalarGalaxy::CelestialBodyParam::Satellite::Type::TaggedSymbol
              ]
            )
          end
          def self.values
          end
        end
      end

      sig do
        override.returns(T::Array[ScalarGalaxy::CelestialBodyParam::Variants])
      end
      def self.variants
      end
    end
  end
end
