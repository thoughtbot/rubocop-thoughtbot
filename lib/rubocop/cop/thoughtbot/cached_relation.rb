# frozen_string_literal: true

module RuboCop
  module Cop
    module Thoughtbot
      # Checks for a `Rails.cache.fetch` block that returns an unloaded
      # Active Record relation.
      #
      # A relation is lazy: building one runs no SQL, and its records are
      # only loaded when something reads them. Cache the relation before
      # that happens and the cache stores the query, not the result. Every
      # cache hit then hands back an unloaded relation that runs the same
      # query again, so the cache saves nothing. Nothing fails and the page
      # still renders, which is why it goes unnoticed: it only shows up as
      # the queries in the log that the cache was meant to remove.
      #
      # Call `.to_a` at the end of the block so the records are loaded and
      # cached as an Array. If callers chain further relation methods onto
      # the cached value, `.load` caches a loaded relation instead, at the
      # cost of a larger cache entry. The Rails caching guide goes further
      # and recommends caching ids or other primitive data rather than
      # Active Record objects, since cached objects go stale when the
      # records change.
      #
      # See https://pawelurbanek.com/rails-active-record-caching and
      # https://guides.rubyonrails.org/caching_with_rails.html#avoid-caching-instances-of-active-record-objects
      #
      # The cop looks at the values a block can return: its last
      # expression, both branches of an `if`, each `case` branch, the value
      # of an assignment, and the elements of an Array or Hash literal. It
      # flags a method chain that starts at a model constant, calls a query
      # method such as `where`, `order` or `includes`, and doesn't end in a
      # method that loads or computes the result (`to_a`, `pluck`, `first`,
      # `count`, `map` and so on). Query methods that Hash and Array share,
      # such as `all`, `none` and `merge`, only count when called on the
      # model itself (`Product.all`).
      #
      # It can't tell that a method returns a relation from its name alone,
      # so it doesn't flag a named scope on its own (`Product.bestsellers`),
      # an association (`store.products`), or a relation returned from a
      # local variable, a helper method, a query object, or a block passed
      # with `&`. A class that isn't a model but defines `all`
      # (`Sidekiq::Queue.all`) is flagged; disable the cop on that line.
      #
      # There is no autocorrect: `.to_a` changes the cached value from a
      # relation to an Array, which breaks callers that chain onto it.
      #
      # @example
      #   # bad
      #   Rails.cache.fetch("bestsellers") do
      #     Product.where(featured: true).order(sales: :desc)
      #   end
      #
      #   # good
      #   Rails.cache.fetch("bestsellers") do
      #     Product.where(featured: true).order(sales: :desc).to_a
      #   end
      #
      #   # good - callers chain onto the cached relation
      #   Rails.cache.fetch("bestsellers") do
      #     Product.where(featured: true).order(sales: :desc).load
      #   end
      #
      #   # good - caches primitive data
      #   Rails.cache.fetch("bestseller_ids") do
      #     Product.where(featured: true).order(sales: :desc).pluck(:id)
      #   end
      #
      #   # bad
      #   Rails.cache.fetch(["bestsellers", store]) do
      #     Product.for_store(store).includes(:variants).bestsellers
      #   end
      #
      #   # good
      #   Rails.cache.fetch(["bestsellers", store]) do
      #     Product.for_store(store).includes(:variants).bestsellers.to_a
      #   end
      #
      class CachedRelation < Base
        MSG = "`%<code>s` is an unloaded relation, so the cache stores the query and " \
              "runs it again on every hit. Call `.to_a` on it, or `.load` if callers " \
              "need a relation. See https://pawelurbanek.com/rails-active-record-caching"

        FETCH_METHODS = %i[fetch fetch_multi].to_set.freeze

        # Methods that build or refine a relation without loading it.
        QUERY_METHODS = %i[
          where rewhere invert_where or and
          order reorder in_order_of limit offset
          includes preload eager_load references
          joins left_joins left_outer_joins
          distinct group having
          unscoped unscope strict_loading extending readonly
        ].to_set.freeze

        # Query methods that Hash, Array or other classes also define
        # (`settings.merge(...)`, `Queue.all`). These only count when called
        # on the constant itself, as in `Product.all` or `Product.none`, or
        # for `select`, when given columns: `select(:id)`.
        SHARED_QUERY_METHODS = %i[
          all none select merge not except only from lock without excluding
        ].to_set.freeze

        # Methods that load a single record. Its associations are relations
        # again, so a query method after one of these still counts.
        RECORD_METHODS = %i[
          find find_by find_by! find_sole_by sole
          first first! second third last last! take take!
        ].to_set.freeze

        # Methods that load the relation, or compute a value from it. Nothing
        # after one of these is a relation.
        VALUE_METHODS = %i[
          to_a to_ary load records reload []
          pluck pick ids
          count size length sum average minimum maximum calculate
          exists? any? many? none? one? empty? present? blank?
          map flat_map collect filter_map each each_slice each_with_index each_with_object
          find_each find_in_batches in_batches inject reduce
          sort sort_by min_by max_by uniq sample shuffle zip
          to_h index_by index_with group_by partition tally to_set
          as_json to_json serializable_hash to_s inspect cache_key cache_version
        ].to_set.freeze

        # @!method cache_fetch?(node)
        def_node_matcher :cache_fetch?, <<~PATTERN
          (send (send _ :cache) FETCH_METHODS ...)
        PATTERN

        def on_block(node)
          return unless cache_fetch?(node.send_node)

          returned_values(node.body).each do |value|
            check_relation(value)
          end
        end
        alias_method :on_numblock, :on_block
        alias_method :on_itblock, :on_block

        private

        def returned_values(node)
          return [] if node.nil?

          case node.type
          when :begin, :kwbegin then returned_values(node.children.last)
          when :if then returned_values(node.if_branch) + returned_values(node.else_branch)
          when :case then case_branches(node).flat_map { |branch| returned_values(branch) }
          when :rescue, :ensure then returned_values(node.children.first)
          when :lvasgn, :ivasgn, :cvasgn, :gvasgn, :casgn, :or_asgn, :and_asgn then returned_values(node.children.last)
          when :array then node.children.flat_map { |element| returned_values(element) }
          when :hash then node.pairs.flat_map { |pair| returned_values(pair.value) }
          else [node]
          end
        end

        def case_branches(node)
          node.when_branches.map(&:body) + [node.else_branch]
        end

        def check_relation(node)
          calls = method_chain(node)
          return if calls.empty?

          root = calls.first.receiver
          return unless model?(root)

          relation_calls = after_last_load(calls)
          return if relation_calls.empty? || block_pass?(relation_calls.last)
          return unless query?(calls.first, relation_calls)

          add_offense(node, message: format(MSG, code: describe(root, calls)))
        end

        # A SCREAMING_CASE constant holds a value (`ENGINES.merge(...)`),
        # not a model.
        def model?(node)
          node&.const_type? && !node.short_name.to_s.match?(/\A[A-Z0-9_]+\z/)
        end

        def query?(first_call, relation_calls)
          relation_calls.any? { |call| QUERY_METHODS.include?(call.method_name) || select_columns?(call) } ||
            (relation_calls.first.equal?(first_call) && SHARED_QUERY_METHODS.include?(first_call.method_name))
        end

        def select_columns?(call)
          call.method?(:select) && call.arguments? && !block_pass?(call)
        end

        def after_last_load(calls)
          index = calls.rindex { |call| RECORD_METHODS.include?(call.method_name) || VALUE_METHODS.include?(call.method_name) }
          return calls unless index
          return [] if VALUE_METHODS.include?(calls[index].method_name)

          calls.drop(index + 1)
        end

        # `select(&:active?)`, like `select { ... }`, is Enumerable's and
        # returns an Array.
        def block_pass?(call)
          call.last_argument&.block_pass_type?
        end

        # The calls from the root receiver outwards. The walk stops at
        # anything that isn't a call, including a call with a block, so
        # `Product.where(...).select { ... }` has no constant root: the
        # block form of `select` (and `map`, `filter` ...) returns an Array.
        def method_chain(node)
          calls = []

          while node&.call_type?
            calls.unshift(node)
            node = node.receiver
          end

          calls
        end

        def describe(root, calls)
          separator = (calls.size == 1) ? "." : "…"
          "#{root.source}#{separator}#{calls.last.method_name}"
        end
      end
    end
  end
end
