# frozen_string_literal: true

module RuboCop
  module Cop
    module Thoughtbot
      # Checks for `member` and `collection` routes, and any other route that
      # adds a custom action to a resource.
      #
      # A custom route names an action where a noun belongs. `post :activate`
      # invents a verb, and the next developer invents another (`deactivate`,
      # `archive`, `mark_as_read`), so no two routes read the same way.
      # Extracting a resource instead keeps every route to the standard HTTP
      # verbs and pushes the naming into nouns, which are far less ambiguous
      # than invented verbs. It is the decision `Thoughtbot/ResourcefulActions`
      # sees one step later, in the controller. Run the two together: this cop
      # points at the route that caused it.
      #
      # The two shapes take different remedies. A `member` route carries the
      # parent's id, so the noun it hides nests under the parent. A
      # `collection` route has no id to nest under, so its noun goes in a
      # namespace alongside the parent instead. Either way the URL barely
      # changes: `/users/:id/activate` becomes `/users/:user_id/activation`,
      # and `/users/search` becomes `/users/searches`.
      #
      # The nested `resource :activation` routes to a plain
      # `ActivationsController`. Add `module: :users` to route it to the
      # `Users::ActivationsController` that `Thoughtbot/ResourcefulActions`
      # suggests.
      #
      # Every spelling of a custom route counts: a route inside a `member`,
      # `collection` or `new` block, one passing `on: :member`,
      # `on: :collection` or `on: :new`, and one declared directly inside a
      # `resources` or `resource` block (Rails nests it under the parent,
      # which makes it a custom action all the same).
      #
      # A route whose `to:` or `action:` names one of the seven resourceful
      # actions is left alone, as is one to a redirect or a Rack app. It adds
      # no custom action, and its controller is already resourceful.
      # Resources nested inside `member` or `collection` are fine too, since
      # they still name a noun.
      #
      # See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
      #
      # @example
      #   # bad
      #   resources :users do
      #     member { post :activate }
      #   end
      #
      #   # bad
      #   resources :users do
      #     post :activate, on: :member
      #   end
      #
      #   # good (a member route becomes a resource nested under its parent)
      #   resources :users do
      #     resource :activation, only: [:create]
      #   end
      #
      #   # bad
      #   resources :users do
      #     collection { get :search }
      #   end
      #
      #   # good (a collection route has no parent id, so it namespaces instead)
      #   namespace :users do
      #     resources :searches, only: [:index] # Users::SearchesController
      #   end
      #
      class ResourcefulRoutes < Base
        MSG = "`%<name>s` is a custom route on a resource — a verb where a " \
              "noun belongs. Extract it into its own resource so the URL " \
              "names a thing and the HTTP verb does the acting. " \
              "See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing"

        RESTRICT_ON_SEND = %i[get post put patch delete options match].freeze
        CUSTOM_SCOPES = %i[member collection new].to_set.freeze
        RESOURCE_METHODS = %i[resources resource].to_set.freeze
        TARGET_KEYS = %i[to action].freeze

        # @!method on_option(node)
        def_node_matcher :on_option, <<~PATTERN
          (send nil? _ ... (hash <(pair (sym :on) ${sym str}) ...>))
        PATTERN

        # Routes have no receiver, so there is no `on_csend` to handle.
        def on_send(node) # rubocop:disable InternalAffairs/OnSendWithoutOnCSend
          return unless node.receiver.nil? && custom_route?(node)

          add_offense(node, message: format(MSG, name: route_name(node)))
        end

        private

        def custom_route?(node)
          return false if resourceful_target?(node)

          on = on_option(node)
          return CUSTOM_SCOPES.include?(on.value.to_sym) if on

          inside_custom_scope?(node) || directly_inside_resource?(node)
        end

        # `get :avatar, on: :member, to: "avatars#show"` already routes to a
        # resourceful action, and `to: redirect("/elsewhere")` to no action
        # at all. Neither leaves a custom action behind.
        def resourceful_target?(node)
          target = route_target(node)
          return false if target.nil?
          return true unless target.type?(:str, :sym)

          ResourcefulActions::RESOURCEFUL_ACTIONS.include?(target.value.to_s.split("#").last.to_sym)
        end

        # The target comes from `to:` or `action:`, or from the value in the
        # `"path" => "controller#action"` spelling.
        def route_target(node)
          options = node.last_argument
          return unless options&.hash_type?

          first = options.pairs.first
          return first.value if options.equal?(node.first_argument) && first&.key&.str_type?

          options.pairs.find { |pair| pair.key.sym_type? && TARGET_KEYS.include?(pair.key.value) }&.value
        end

        def inside_custom_scope?(node)
          node.each_ancestor(:block).any? do |block|
            routing_block?(block, CUSTOM_SCOPES) && !block.send_node.arguments?
          end
        end

        # Inside a `resources` block, Rails nests a bare route under the
        # parent (`/users/:user_id/activate`). Inside `resource`, it makes it
        # a member route. Either way it is a custom action on the resource.
        def directly_inside_resource?(node)
          block = node.each_ancestor(:block).first
          block && routing_block?(block, RESOURCE_METHODS)
        end

        def routing_block?(block, methods)
          send_node = block.send_node
          send_node.receiver.nil? && methods.include?(send_node.method_name)
        end

        def route_name(node)
          first = node.first_argument
          first = first.pairs.first&.key if first&.hash_type?

          return node.method_name unless first

          first.type?(:sym, :str) ? first.value : first.source
        end
      end
    end
  end
end
