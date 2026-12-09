# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Thoughtbot::ServiceObject, :config do
  describe "classes in app/services/" do
    it "registers an offense for a class in app/services/" do
      expect_offense(<<~RUBY, "app/services/subscription_renewal.rb")
        class SubscriptionRenewal
              ^^^^^^^^^^^^^^^^^^^ `SubscriptionRenewal` lives in `app/services/` — model it as a domain noun in `app/models/` with verbs for methods (`Charge#process`, not `ChargeService.call`), so the domain keeps its vocabulary. See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
          def renew
          end

          def cancel
          end
        end
      RUBY
    end

    it "registers an offense for a class namespaced in a module" do
      expect_offense(<<~RUBY, "app/services/billing/charge_order.rb")
        module Billing
          class ChargeOrder
                ^^^^^^^^^^^ `ChargeOrder` lives in `app/services/` — model it as a domain noun in `app/models/` with verbs for methods (`Charge#process`, not `ChargeService.call`), so the domain keeps its vocabulary. See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
          end
        end
      RUBY
    end

    it "registers one offense for a class and the classes nested in it" do
      expect_offense(<<~RUBY, "app/services/rich_text_formatter.rb")
        class RichTextFormatter
              ^^^^^^^^^^^^^^^^^ `RichTextFormatter` lives in `app/services/` — model it as a domain noun in `app/models/` with verbs for methods (`Charge#process`, not `ChargeService.call`), so the domain keeps its vocabulary. See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
          class AutoLink < Formatter
            def call
            end
          end

          class Error < StandardError
          end
        end
      RUBY
    end

    it "registers an offense for each top-level class" do
      expect_offense(<<~RUBY, "app/services/invoices.rb")
        class ApproveInvoice
              ^^^^^^^^^^^^^^ `ApproveInvoice` lives in `app/services/` — model it as a domain noun in `app/models/` with verbs for methods (`Charge#process`, not `ChargeService.call`), so the domain keeps its vocabulary. See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
        end

        class VoidInvoice
              ^^^^^^^^^^^ `VoidInvoice` lives in `app/services/` — model it as a domain noun in `app/models/` with verbs for methods (`Charge#process`, not `ChargeService.call`), so the domain keeps its vocabulary. See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
        end
      RUBY
    end

    it "does not register an offense for a module" do
      expect_no_offenses(<<~RUBY, "app/services/feature_flags.rb")
        module FeatureFlags
          def self.enabled?(name)
          end
        end
      RUBY
    end
  end

  describe "classes named for a role" do
    it "registers an offense for a class named *Service" do
      expect_offense(<<~RUBY, "app/models/charge_service.rb")
        class ChargeService
              ^^^^^^^^^^^^^ `ChargeService` is named for a role (`*Service`), not a thing — model it as a domain noun in `app/models/` with verbs for methods (`Charge#process`, not `ChargeService.call`), so the domain keeps its vocabulary. See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
          def charge
          end

          def refund
          end
        end
      RUBY
    end

    it "registers an offense for a class named *Handler" do
      expect_offense(<<~RUBY, "app/lib/webhook_handler.rb")
        class Stripe::WebhookHandler
              ^^^^^^^^^^^^^^^^^^^^^^ `Stripe::WebhookHandler` is named for a role (`*Handler`), not a thing — model it as a domain noun in `app/models/` with verbs for methods (`Charge#process`, not `ChargeService.call`), so the domain keeps its vocabulary. See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
        end
      RUBY
    end

    it "does not register an offense for a class named exactly Service" do
      expect_no_offenses(<<~RUBY, "app/models/content_delivery_network/service.rb")
        module ContentDeliveryNetwork
          class Service
          end
        end
      RUBY
    end

    it "does not register an offense for a role-named class nested in a framework class" do
      expect_no_offenses(<<~RUBY, "app/avo/actions/block_user.rb")
        class Avo::Actions::BlockUser < Avo::Actions::ApplicationAction
          class ActionHandler < Avo::Actions::ActionHandler
            def handle_record(user)
            end
          end
        end
      RUBY
    end
  end

  describe "classes whose only public method is call or perform" do
    it "registers an offense for an instance `call`" do
      expect_offense(<<~RUBY, "app/models/accounts/fetch_owners.rb")
        class Accounts::FetchOwners
              ^^^^^^^^^^^^^^^^^^^^^ `Accounts::FetchOwners` exposes only `call` — model it as a domain noun in `app/models/` with verbs for methods (`Charge#process`, not `ChargeService.call`), so the domain keeps its vocabulary. See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
          def call
            Account.where(role: :owner)
          end
        end
      RUBY
    end

    it "registers an offense for a class method `call`" do
      expect_offense(<<~RUBY, "app/queries/visible_accounts.rb")
        class VisibleAccounts
              ^^^^^^^^^^^^^^^ `VisibleAccounts` exposes only `call` — model it as a domain noun in `app/models/` with verbs for methods (`Charge#process`, not `ChargeService.call`), so the domain keeps its vocabulary. See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
          def self.call(user:)
            Account.where(owner: user)
          end
        end
      RUBY
    end

    it "registers an offense for `perform` on both the class and the instance" do
      expect_offense(<<~RUBY, "app/lib/audit/missing_translations.rb")
        module Audit
          class MissingTranslations
                ^^^^^^^^^^^^^^^^^^^ `MissingTranslations` exposes only `perform` — model it as a domain noun in `app/models/` with verbs for methods (`Charge#process`, not `ChargeService.call`), so the domain keeps its vocabulary. See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
            def self.perform(catalogue)
              new(catalogue).perform
            end

            def initialize(catalogue)
              @catalogue = catalogue
            end

            def perform
              report
            end

            private

            def report
            end
          end
        end
      RUBY
    end

    it "registers an offense for `call` defined in `class << self`" do
      expect_offense(<<~RUBY, "app/models/order_sync.rb")
        class OrderSync
              ^^^^^^^^^ `OrderSync` exposes only `call` — model it as a domain noun in `app/models/` with verbs for methods (`Charge#process`, not `ChargeService.call`), so the domain keeps its vocabulary. See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
          class << self
            def call(order)
            end

            private

            def payload(order)
            end
          end
        end
      RUBY
    end

    it "registers an offense for a subclass of a service base class" do
      expect_offense(<<~RUBY, "app/models/charge_order.rb")
        class ChargeOrder < ApplicationService
              ^^^^^^^^^^^ `ChargeOrder` exposes only `call` — model it as a domain noun in `app/models/` with verbs for methods (`Charge#process`, not `ChargeService.call`), so the domain keeps its vocabulary. See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
          def call
          end
        end
      RUBY
    end

    it "does not register an offense for a class with other public methods" do
      expect_no_offenses(<<~RUBY, "app/models/charge.rb")
        class Charge
          def call
          end

          def amount
          end
        end
      RUBY
    end

    it "does not register an offense when a public reader joins `call`" do
      expect_no_offenses(<<~RUBY, "app/models/charge.rb")
        class Charge
          attr_reader :order

          def call
          end
        end
      RUBY
    end

    it "registers an offense when the only reader is private" do
      expect_offense(<<~RUBY, "app/models/charge.rb")
        class Charge
              ^^^^^^ `Charge` exposes only `call` — model it as a domain noun in `app/models/` with verbs for methods (`Charge#process`, not `ChargeService.call`), so the domain keeps its vocabulary. See https://dimiterpetrov.com/blog/service-objects-are-poorly-named-models/
          def call
          end

          private

          attr_reader :order
        end
      RUBY
    end

    it "does not register an offense for a class with no public methods" do
      expect_no_offenses(<<~RUBY, "app/models/charge.rb")
        class Charge
          def initialize(order)
            @order = order
          end
        end
      RUBY
    end

    it "does not register an offense for a job in app/jobs/" do
      expect_no_offenses(<<~RUBY, "app/jobs/fastly_purge.rb")
        class FastlyPurge
          def perform(path)
          end
        end
      RUBY
    end

    it "does not register an offense for an ActiveJob subclass" do
      expect_no_offenses(<<~RUBY, "app/models/order_refund_job.rb")
        class OrderRefundJob < ApplicationJob
          def perform(order)
            order.refund!
          end
        end
      RUBY
    end

    it "does not register an offense for a Sidekiq job" do
      expect_no_offenses(<<~RUBY, "app/models/hard_worker.rb")
        class HardWorker
          include Sidekiq::Job

          def perform(id)
          end
        end
      RUBY
    end

    it "does not register an offense for a Sidekiq worker" do
      expect_no_offenses(<<~RUBY, "app/models/hard_worker.rb")
        class HardWorker
          include Sidekiq::Worker

          def perform(id)
          end
        end
      RUBY
    end

    it "does not register an offense for Rack middleware" do
      expect_no_offenses(<<~RUBY, "app/middleware/typography.rb")
        class Typography
          def initialize(app)
            @app = app
          end

          def call(env)
            @app.call(env)
          end
        end
      RUBY
    end

    it "does not register an offense for a subclass filling in its parent's `call`" do
      expect_no_offenses(<<~RUBY, "app/models/suspended_user_guard.rb")
        class SuspendedUserGuard < Clearance::SignInGuard
          def call
            next_guard
          end
        end
      RUBY
    end

    it "does not register an offense for a ViewComponent rendered with `call`" do
      expect_no_offenses(<<~RUBY, "app/components/badge_component.rb")
        class BadgeComponent < ApplicationComponent
          def call
            content_tag(:span, content)
          end
        end
      RUBY
    end

    it "does not register an offense for a subclass of a Struct" do
      expect_no_offenses(<<~RUBY, "app/models/charge.rb")
        class Charge < Struct.new(:order)
          def call
          end
        end
      RUBY
    end

    it "does not register an offense for a class nested in another class" do
      expect_no_offenses(<<~RUBY, "app/models/rich_text.rb")
        class RichText
          def to_s
          end

          class AutoLink
            def call
            end
          end
        end
      RUBY
    end
  end
end
