# frozen_string_literal: true

module ScalarGalaxy
  module Models
    # A celestial body which can be either a planet or a satellite
    #
    # @see ScalarGalaxy::Resources::CelestialBodies#create
    module CelestialBody
      extend ScalarGalaxy::Internal::Type::Union

      discriminator :type

      variant -> { ScalarGalaxy::Planet }

      variant -> { ScalarGalaxy::CelestialBody::Satellite }

      class Satellite < ScalarGalaxy::Internal::Type::BaseModel
        # @!attribute name
        #
        #   @return [String]
        required :name, String

        # @!attribute description
        #
        #   @return [String, nil]
        optional :description, String, nil?: true

        # @!attribute diameter
        #   Diameter in kilometers
        #
        #   @return [Float, nil]
        optional :diameter, Float

        # @!attribute orbit
        #
        #   @return [ScalarGalaxy::Models::CelestialBody::Satellite::Orbit, nil]
        optional :orbit, -> { ScalarGalaxy::CelestialBody::Satellite::Orbit }

        # @!attribute type
        #
        #   @return [Symbol, ScalarGalaxy::Models::CelestialBody::Satellite::Type, nil]
        optional :type, enum: -> { ScalarGalaxy::CelestialBody::Satellite::Type }

        response_only do
          # @!attribute id
          #
          #   @return [Integer, nil]
          optional :id, Integer
        end

        # @!method initialize(name:, id: nil, description: nil, diameter: nil, orbit: nil, type: nil)
        #   @param name [String]
        #
        #   @param id [Integer]
        #
        #   @param description [String, nil]
        #
        #   @param diameter [Float] Diameter in kilometers
        #
        #   @param orbit [ScalarGalaxy::Models::CelestialBody::Satellite::Orbit]
        #
        #   @param type [Symbol, ScalarGalaxy::Models::CelestialBody::Satellite::Type]

        # @see ScalarGalaxy::Models::CelestialBody::Satellite#orbit
        class Orbit < ScalarGalaxy::Internal::Type::BaseModel
          # @!attribute distance
          #   Average distance from the planet in kilometers
          #
          #   @return [Float, nil]
          optional :distance, Float

          # @!attribute orbital_period
          #   Orbital period in Earth days
          #
          #   @return [Float, nil]
          optional :orbital_period, Float, api_name: :orbitalPeriod

          # @!attribute planet
          #   A planet in the Scalar Galaxy
          #
          #   @return [ScalarGalaxy::Models::Planet, nil]
          optional :planet, -> { ScalarGalaxy::Planet }

          # @!method initialize(distance: nil, orbital_period: nil, planet: nil)
          #   @param distance [Float] Average distance from the planet in kilometers
          #
          #   @param orbital_period [Float] Orbital period in Earth days
          #
          #   @param planet [ScalarGalaxy::Models::Planet] A planet in the Scalar Galaxy
        end

        # @see ScalarGalaxy::Models::CelestialBody::Satellite#type
        module Type
          extend ScalarGalaxy::Internal::Type::Enum

          MOON = :moon
          ASTEROID = :asteroid
          COMET = :comet

          # @!method self.values
          #   @return [Array<Symbol>]
        end
      end

      # @!method self.variants
      #   @return [Array(ScalarGalaxy::Models::Planet, ScalarGalaxy::Models::CelestialBody::Satellite)]
    end
  end
end
