# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Thoughtbot::CachedRelation, :config do
  it "registers an offense for a relation returned from Rails.cache.fetch" do
    expect_offense(<<~RUBY)
      Rails.cache.fetch("featured") do
        Product.where(featured: true)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `Product.where` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
      end
    RUBY
  end

  it "registers an offense for a chain ending in a named scope" do
    expect_offense(<<~RUBY)
      Rails.cache.fetch(["bestsellers", store], expires_in: 1.hour) do
        Product.for_store(store)
        ^^^^^^^^^^^^^^^^^^^^^^^^ `Product…bestsellers` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
          .includes(:variants)
          .bestsellers
      end
    RUBY
  end

  it "registers an offense for a relation from a bare cache call" do
    expect_offense(<<~RUBY)
      cache.fetch("recent") { Product.order(created_at: :desc).limit(10) }
                              ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `Product…limit` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
    RUBY
  end

  it "registers an offense for a relation returned from fetch_multi" do
    expect_offense(<<~RUBY)
      Rails.cache.fetch_multi(*stores) do |store|
        Product.where(store: store)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^ `Product.where` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
      end
    RUBY
  end

  it "registers an offense for a relation returned from a numbered-parameter block" do
    expect_offense(<<~RUBY)
      Rails.cache.fetch_multi(*stores) { Product.where(store: _1) }
                                         ^^^^^^^^^^^^^^^^^^^^^^^^ `Product.where` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
    RUBY
  end

  it "registers an offense for a relation returned from an it block", :ruby34 do
    expect_offense(<<~RUBY)
      Rails.cache.fetch_multi(*stores) { Product.where(store: it) }
                                         ^^^^^^^^^^^^^^^^^^^^^^^^ `Product.where` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
    RUBY
  end

  it "registers an offense for a namespaced model" do
    expect_offense(<<~RUBY)
      Rails.cache.fetch("catalog") { Shop::Product.all }
                                     ^^^^^^^^^^^^^^^^^ `Shop::Product.all` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
    RUBY
  end

  it "registers an offense for each branch of a conditional" do
    expect_offense(<<~RUBY)
      Rails.cache.fetch("featured") do
        featured_only ? Product.where(featured: true) : Product.all
                                                        ^^^^^^^^^^^ `Product.all` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
                        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `Product.where` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
      end
    RUBY
  end

  it "registers an offense for a case branch" do
    expect_offense(<<~RUBY)
      Rails.cache.fetch(["products", sort]) do
        case sort
        when "name" then Product.order(:name)
                         ^^^^^^^^^^^^^^^^^^^^ `Product.order` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
        else Product.order(:id).to_a
        end
      end
    RUBY
  end

  it "registers an offense for an assigned relation" do
    expect_offense(<<~RUBY)
      Rails.cache.fetch("featured") do
        @featured = Product.where(featured: true)
                    ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `Product.where` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
      end
    RUBY
  end

  it "registers an offense for a relation inside a Hash literal" do
    expect_offense(<<~RUBY)
      Rails.cache.fetch("home") do
        {featured: Product.where(featured: true), count: Product.count}
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `Product.where` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
      end
    RUBY
  end

  it "registers an offense for a relation returned from a begin block with rescue" do
    expect_offense(<<~RUBY)
      Rails.cache.fetch("featured") do
        Product.where(featured: true)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `Product.where` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
      rescue ActiveRecord::StatementInvalid
        []
      end
    RUBY
  end

  it "registers an offense for a query on an association of a loaded record" do
    expect_offense(<<~RUBY)
      Rails.cache.fetch("first_store_products") { Store.first.products.where(featured: true) }
                                                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `Store…where` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
    RUBY
  end

  it "registers an offense for a query method that other classes share, called on the model" do
    expect_offense(<<~RUBY)
      Rails.cache.fetch("hidden") { Product.none }
                                    ^^^^^^^^^^^^ `Product.none` is an unloaded relation, so the cache stores the query and runs it again on every hit. Call `.to_a` on it, or `.load` if callers need a relation. See https://pawelurbanek.com/rails-active-record-caching
    RUBY
  end

  it "accepts a value read from a loaded record" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch("first_store_name") { Store.where(open: true).first.name }
    RUBY
  end

  it "accepts a chain ending in a block argument, which returns an Array" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch("in_stock") { Product.where(featured: true).select(&:in_stock?) }
    RUBY
  end

  it "accepts a chain that continues past a loaded value" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch("featured") do
        [
          Product.all.sort_by(&:name).first(10),
          Product.where(featured: true).as_json.merge(total: 1),
          Product.all[0]
        ]
      end
    RUBY
  end

  it "accepts a Hash or Array method that shares a name with a query method" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch("context") { ContextBuilder.new(project).call.merge(source: "cache") }
    RUBY
  end

  it "accepts a SCREAMING_CASE constant, which holds a value rather than a model" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch("engines") { DEFAULT_ENGINES.merge(yaml: YamlEngine) }
    RUBY
  end

  it "accepts a relation loaded with to_a" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch("featured") do
        Product.where(featured: true).to_a
      end
    RUBY
  end

  it "accepts a relation loaded with load" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch("featured") { Product.where(featured: true).load }
    RUBY
  end

  it "accepts a chain that computes a value" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch("stats") do
        [
          Product.where(featured: true).pluck(:id),
          Product.where(featured: true).count,
          Product.order(:name).first,
          Product.where(featured: true).map(&:name)
        ]
      end
    RUBY
  end

  it "accepts a chain ending in a block, which returns an Array" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch("featured") do
        Product.where(featured: true).select { |product| product.in_stock? }
      end
    RUBY
  end

  it "accepts a named scope on its own, which can't be told from a class method" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch("bestsellers") { Product.bestsellers }
    RUBY
  end

  it "accepts a chain with no query method" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch("rates") { ExchangeRates.new(client).latest }
    RUBY
  end

  it "accepts a chain that doesn't start at a constant" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch(["products", store]) do
        store.products.where(featured: true)
      end
    RUBY
  end

  it "accepts a query method called on self" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch("menu") { all(sort: :position) }
    RUBY
  end

  it "accepts a relation that isn't returned" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.fetch("featured_ids") do
        products = Product.where(featured: true)
        products.ids
      end
    RUBY
  end

  it "accepts fetch on something other than a cache" do
    expect_no_offenses(<<~RUBY)
      settings.fetch(:products) { Product.where(featured: true) }
    RUBY
  end

  it "accepts a cache read" do
    expect_no_offenses(<<~RUBY)
      Rails.cache.read("featured") || Product.where(featured: true)
    RUBY
  end
end
