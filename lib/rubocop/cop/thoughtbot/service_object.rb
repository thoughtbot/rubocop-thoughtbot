# frozen_string_literal: true

module RuboCop
  module Cop
    module Thoughtbot
      # Checks for service objects: classes in `app/services/`, classes named
      # `*Service` or `*Handler`, and classes whose only public method is
      # `call` or `perform`.
      #
      # A service object is a class named for an action rather than a thing.
      # `ChargeService.call(order)` tells you something happened; it doesn't
      # tell you what the domain calls it. Name the noun instead and give it a
      # verb: `Charge.new(order).process`. The domain keeps its vocabulary, the
      # class has somewhere to grow other behaviour, and it lives in
      # `app/models/` with the rest of the domain, namespaced where it helps
      # (`LineItems::Price`). `app/models/` isn't only for Active Record.
      #
      # See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
      # and thoughtbot's Rails guides
      # (https://github.com/thoughtbot/guides/blob/main/rails/ai-rules/rules/models.md).
      # 37signals make the same argument for `recording.incinerate` over
      # `Recording::IncinerationService.execute(recording)` in
      # https://dev.37signals.com/vanilla-rails-is-plenty/
      #
      # This cop is disabled by default. On an app with an `app/services/`
      # directory, its first run reports every class in it: that is an
      # architectural decision, not a list of mistakes. Enable it once you've
      # decided to stop adding to the pattern, and record what already exists
      # in `.rubocop_todo.yml` (`rubocop --auto-gen-config`) so the cop
      # guards new code:
      #
      #   Thoughtbot/ServiceObject:
      #     Enabled: true
      #
      # It reports each top-level class once. Classes nested inside another
      # class are its implementation, so they're judged with it.
      #
      # The `call`/`perform` check skips classes whose single method is an
      # interface someone else defined:
      #
      # * jobs: anything in `app/jobs/` or `app/workers/`, and classes that
      #   include a `Job` or `Worker` module (Sidekiq, Shoryuken)
      # * Rack middleware: `initialize(app)` with `call(env)`
      # * subclasses, which are filling in their parent's contract
      #   (ViewComponent, Clearance guards, log formatters), unless the parent
      #   is itself a service (`< ApplicationService`)
      #
      # @example
      #   # bad
      #   # app/services/charge_service.rb
      #   class ChargeService
      #     def self.call(order)
      #     end
      #   end
      #
      #   # good
      #   # app/models/charge.rb
      #   class Charge
      #     def initialize(order)
      #     end
      #
      #     def process
      #     end
      #   end
      #
      #   # bad
      #   class Accounts::FetchOwners
      #     def call = Account.where(role: :owner)
      #   end
      #
      #   # good
      #   class Account < ApplicationRecord
      #     def self.owners = where(role: :owner)
      #   end
      #
      #   # bad
      #   class ChargeOrder < ApplicationService
      #     def call
      #     end
      #   end
      #
      #   # good - `perform` is ActiveJob's interface, not a naming choice
      #   class OrderRefundJob < ApplicationJob
      #     def perform(order) = order.refund!
      #   end
      #
      class ServiceObject < Base
        MSG = "`%<name>s` %<reason>s — model it as a domain noun in " \
              "`app/models/` with verbs for methods (`Charge#process`, not " \
              "`ChargeService.call`), so the domain keeps its vocabulary. " \
              "See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/"

        SERVICES_PATH = %r{(\A|/)app/services/}
        JOBS_PATH = %r{(\A|/)app/(jobs|workers)/}
        SUFFIXES = %w[Service Handler].freeze
        CALLABLE_METHODS = %i[call perform].freeze
        ATTRIBUTE_METHODS = %i[attr_reader attr_writer attr_accessor].freeze
        VISIBILITY_MODIFIERS = %i[public protected private].freeze

        # @!method worker_include?(node)
        def_node_matcher :worker_include?, <<~PATTERN
          (send nil? :include (const !nil? {:Job :Worker}))
        PATTERN

        def on_class(node)
          return if node.each_ancestor(:class, :sclass).any?

          reason = offense_reason(node)
          return unless reason

          add_offense(node.loc.name, message: format(MSG, name: node.identifier.source, reason: reason))
        end

        private

        def offense_reason(node)
          if SERVICES_PATH.match?(processed_source.file_path)
            "lives in `app/services/`"
          elsif (suffix = role_suffix(node))
            "is named for a role (`*#{suffix}`), not a thing"
          elsif (method = callable_method(node))
            "exposes only `#{method}`"
          end
        end

        def role_suffix(node)
          name = node.identifier.short_name.to_s
          SUFFIXES.find { |suffix| name.end_with?(suffix) && name != suffix }
        end

        def callable_method(node)
          return if job?(node) || rack_middleware?(node) || implements_parent_interface?(node)

          public_methods = public_method_names(node.body) - [:initialize]
          return if public_methods.empty?
          return unless public_methods.all? { |name| CALLABLE_METHODS.include?(name) }

          public_methods.first
        end

        # ActiveJob subclasses are covered by `implements_parent_interface?`;
        # Sidekiq and Shoryuken workers are mixed in instead.
        def job?(node)
          JOBS_PATH.match?(processed_source.file_path) ||
            body_children(node.body).any? { |child| worker_include?(child) }
        end

        # A subclass whose only public method is `call` is usually filling in
        # its parent's contract: a ViewComponent, a Clearance guard, a log
        # formatter, a strategy. Its shape is the parent's design, not a
        # naming choice. The exception is a parent that is itself named as a
        # service (`ApplicationService`), which exists to make `.call` the
        # house style.
        def implements_parent_interface?(node)
          parent = node.parent_class
          return false unless parent
          return true unless parent.const_type?

          parent_name = parent.short_name.to_s
          SUFFIXES.none? { |suffix| parent_name.end_with?(suffix) }
        end

        # Rack middleware is constructed with the next app and must answer
        # `call(env)`: the interface is Rack's, not a naming choice.
        def rack_middleware?(node)
          initializer = body_children(node.body).find { |child| child.def_type? && child.method?(:initialize) }
          initializer&.first_argument&.name == :app
        end

        def public_method_names(body)
          visibility = :public
          names = []
          hidden = []

          body_children(body).each do |child|
            if child.sclass_type?
              names.concat(public_method_names(child.body))
            elsif child.defs_type?
              names << child.method_name
            elsif child.def_type?
              names << child.method_name if visibility == :public
            elsif visibility_modifier?(child)
              child.arguments.empty? ? visibility = child.method_name : hidden.concat(symbol_arguments(child))
            elsif child.send_type? && child.receiver.nil? && child.method?(:private_class_method)
              hidden.concat(symbol_arguments(child))
            elsif attribute?(child) && visibility == :public
              names.concat(attribute_names(child))
            end
          end

          (names - hidden).uniq
        end

        def body_children(body)
          return [] unless body

          body.begin_type? ? body.children : [body]
        end

        def visibility_modifier?(node)
          node.send_type? && node.receiver.nil? && VISIBILITY_MODIFIERS.include?(node.method_name)
        end

        def attribute?(node)
          node.send_type? && node.receiver.nil? && ATTRIBUTE_METHODS.include?(node.method_name)
        end

        def symbol_arguments(node)
          return [] if node.method?(:public)

          node.arguments.select(&:sym_type?).map(&:value)
        end

        def attribute_names(node)
          names = node.arguments.select(&:sym_type?).map(&:value)
          names += names.map { |name| :"#{name}=" } unless node.method?(:attr_reader)
          names
        end
      end
    end
  end
end
