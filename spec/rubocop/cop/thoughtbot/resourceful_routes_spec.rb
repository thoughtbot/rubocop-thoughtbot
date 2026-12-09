# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Thoughtbot::ResourcefulRoutes, :config do
  it "registers an offense for a route in a member block" do
    expect_offense(<<~RUBY)
      resources :users do
        member { post :activate }
                 ^^^^^^^^^^^^^^ `activate` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
      end
    RUBY
  end

  it "registers an offense for each route in a collection block" do
    expect_offense(<<~RUBY)
      resources :users do
        collection do
          get :search
          ^^^^^^^^^^^ `search` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
          get :export
          ^^^^^^^^^^^ `export` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
        end
      end
    RUBY
  end

  it "registers an offense for a route passing on: :member" do
    expect_offense(<<~RUBY)
      resources :users do
        post :activate, on: :member
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^ `activate` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
      end
    RUBY
  end

  it "registers an offense for a route passing on: :collection" do
    expect_offense(<<~RUBY)
      resources :users do
        get :search, on: :collection
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `search` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
      end
    RUBY
  end

  it "registers an offense for a route on the new scope" do
    expect_offense(<<~RUBY)
      resources :users do
        get :preview, on: :new
        ^^^^^^^^^^^^^^^^^^^^^^ `preview` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
        new do
          post :preview
          ^^^^^^^^^^^^^ `preview` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
        end
      end
    RUBY
  end

  it "registers an offense for a route directly inside resources" do
    expect_offense(<<~RUBY)
      resources :users do
        post :activate
        ^^^^^^^^^^^^^^ `activate` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
      end
    RUBY
  end

  it "registers an offense for a route directly inside a singular resource" do
    expect_offense(<<~RUBY)
      resource :session, only: [:create, :destroy] do
        post "verify", to: "sessions#verify", as: :verify
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `verify` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
      end
    RUBY
  end

  it "registers an offense for a route named with a string" do
    expect_offense(<<~RUBY)
      resources :users do
        member do
          get "me"
          ^^^^^^^^ `me` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
        end
      end
    RUBY
  end

  it "registers an offense for a route to a custom action on another controller" do
    expect_offense(<<~RUBY)
      resources :users do
        collection do
          get :search, to: "user_searches#search", as: :search
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `search` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
        end
      end
    RUBY
  end

  it "registers an offense for a route naming a custom action" do
    expect_offense(<<~RUBY)
      resources :drafts do
        member do
          post "restore/:version_id", action: :restore
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `restore/:version_id` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
        end
      end
    RUBY
  end

  it "registers an offense for a route spelled as path => controller#action" do
    expect_offense(<<~RUBY)
      resources :users do
        member do
          get "status" => "users#status"
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `status` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
        end
      end
    RUBY
  end

  it "registers an offense for a match route" do
    expect_offense(<<~RUBY)
      resources :users do
        member do
          match :activate, via: [:get, :post]
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `activate` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
        end
      end
    RUBY
  end

  it "registers an offense for a route in a nested resource" do
    expect_offense(<<~RUBY)
      resources :projects do
        resources :tasks do
          patch :reorder, on: :collection
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `reorder` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
        end
      end
    RUBY
  end

  it "registers an offense for a route in a scope inside a member block" do
    expect_offense(<<~RUBY)
      resources :users do
        member do
          scope module: :users do
            post :activate
            ^^^^^^^^^^^^^^ `activate` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
          end
        end
      end
    RUBY
  end

  it "registers an offense for a standard action given a custom route" do
    expect_offense(<<~RUBY)
      resources :notifications do
        collection do
          delete :destroy
          ^^^^^^^^^^^^^^^ `destroy` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
        end
      end
    RUBY
  end

  it "registers an offense in a routes file drawn from config/routes" do
    expect_offense(<<~RUBY, "config/routes/admin.rb")
      namespace :admin do
        resources :users do
          post :impersonate, on: :member
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ `impersonate` is a custom route on a resource — a verb where a noun belongs. Extract it into its own resource so the URL names a thing and the HTTP verb does the acting. See https://thoughtbot.com/blog/in-relentless-pursuit-of-rest-ish-routing
        end
      end
    RUBY
  end
  it "accepts a resource nested in a member or collection block" do
    expect_no_offenses(<<~RUBY)
      resources :users do
        member do
          resource :activation, only: [:create]
        end

        collection do
          resources :searches, only: [:index]
        end
      end
    RUBY
  end

  it "accepts a route to a resourceful action" do
    expect_no_offenses(<<~RUBY)
      resources :users do
        get :avatar, on: :member, to: "avatars#show"
        get "archived", action: :index, defaults: {status: "archived"}
        get "/dependencies" => "dependencies#show"

        collection do
          get :teams, to: "users/teams#index"
          delete "transfer", to: "users/transfers#destroy"
        end
      end
    RUBY
  end

  it "accepts a redirect" do
    expect_no_offenses(<<~RUBY)
      resources :users do
        collection do
          get "transfer", to: redirect("/users/transfer/organization")
        end
      end
    RUBY
  end

  it "accepts routes outside a resource" do
    expect_no_offenses(<<~RUBY)
      get "search", to: "search#search"
      root "projects#index"

      namespace :admin do
        get "dashboard", to: "dashboards#show"
      end

      scope module: :users do
        post :activate
      end
    RUBY
  end

  it "accepts the remedies" do
    expect_no_offenses(<<~RUBY)
      resources :users do
        resource :activation, only: [:create]
      end

      namespace :users do
        resources :searches, only: [:index]
      end
    RUBY
  end

  it "accepts member and collection called with a receiver or arguments" do
    expect_no_offenses(<<~RUBY)
      resources :users do
        team.member { get :search }
        collection(:archived) { get :search }
      end
    RUBY
  end

  it "ignores files that aren't routes files" do
    expect_no_offenses(<<~RUBY, "app/models/user.rb")
      resources :users do
        member { post :activate }
      end
    RUBY
  end
end
