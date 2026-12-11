# frozen_string_literal: true

module ScalarGalaxy
  module Internal
    module Type
      # @api private
      #
      # A value from among a specified list of options. OpenAPI enum values map to Ruby
      # values in the SDK as follows:
      #
      # 1. boolean => true | false
      # 2. integer => Integer
      # 3. float => Float
      # 4. string => Symbol
      #
      # We can therefore convert string values to Symbols, but can't convert other
      # values safely.
      #
      module Enum
        include ScalarGalaxy::Internal::Type::Converter
        include ScalarGalaxy::Internal::Util::SorbetRuntimeSupport

        # @api private
        #
        # Records each member as the module defines it. `Module#constants` lists a module's
        # constants in no particular order, so `values` reads this list to report the members in
        # the order the spec declares them.
        #
        # @param name [Symbol]
        def const_added(name)
          super
          (@declared_members ||= []) << name
        end

        # All of the valid Symbol values for this enum, in declared order.
        #
        # @return [Array<NilClass, Boolean, Integer, Float, Symbol>]
        def values = (@declared_members || constants).map { const_get(_1) }

        # @api public
        #
        # @param other [Object]
        #
        # @return [Boolean]
        def ===(other) = values.include?(other)

        # @api public
        #
        # @param other [Object]
        #
        # @return [Boolean]
        def ==(other)
          # rubocop:disable-next Style/CaseEquality
          ScalarGalaxy::Internal::Type::Enum === other && other.values.to_set == values.to_set
        end

        # @api public
        #
        # @return [Integer]
        def hash = values.to_set.hash

        # @api private
        #
        # Unlike with primitives, `Enum` additionally validates that the value is a member
        # of the enum.
        #
        # @param value [String, Symbol, Object]
        #
        # @param state [Hash{Symbol=>Object}] .
        #
        #   @option state [Boolean] :translate_names
        #
        #   @option state [Boolean] :strictness
        #
        #   @option state [Hash{Symbol=>Object}] :exactness
        #
        #   @option state [Class<StandardError>] :error
        #
        #   @option state [Integer] :branched
        #
        # @return [Symbol, Object]
        def coerce(value, state:)
          exactness = state.fetch(:exactness)
          val = value.is_a?(String) ? value.to_sym : value

          if values.include?(val)
            exactness[:yes] += 1
            val
          elsif values.first&.class == val.class
            exactness[:maybe] += 1
            value
          else
            exactness[:no] += 1
            state[:error] = TypeError.new("#{value.class} can't be coerced into #{self}")
            value
          end
        end

        # @!method dump(value, state:)
        #   @api private
        #
        #   @param value [Symbol, Object]
        #
        #   @param state [Hash{Symbol=>Object}] .
        #
        #     @option state [Boolean] :can_retry
        #
        #   @return [Symbol, Object]

        # @api private
        #
        # @return [Object]
        def to_sorbet_type
          types =
            values
            .map { ScalarGalaxy::Internal::Util::SorbetRuntimeSupport.to_sorbet_type(_1) }
            .uniq
          case types
          in []
            T.noreturn
          in [type]
            type
          else
            T.any(*types)
          end
        end

        # @api private
        #
        # @param depth [Integer]
        #
        # @return [String]
        def inspect(depth: 0)
          return is_a?(Module) ? super() : self.class.name if depth.positive?

          members =
            values.map do
              ScalarGalaxy::Internal::Type::Converter.inspect(_1, depth: depth.succ)
            end
          prefix = is_a?(Module) ? name : self.class.name

          "#{prefix}[#{members.join(" | ")}]"
        end
      end
    end
  end
end
