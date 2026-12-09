# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Thoughtbot::CommentedSteps, :config do
  it "registers an offense for a method with three commented steps" do
    expect_offense(<<~RUBY)
      def perform(import)
          ^^^^^^^ `perform` is divided into 3 commented steps — give each step a name, or delete the comment where the code already says it. See https://thoughtbot.com/ruby-science/extract-method.html
        # Drop the header row
        rows = CSV.parse(import.file.download).drop(1)

        # A row with no email can't become a member
        rows = rows.select { |row| row[2].present? }

        # Create the members
        rows.each do |row|
          Member.create!(name: row[0], email: row[2])
        end
      end
    RUBY
  end

  it "registers an offense for a class method" do
    expect_offense(<<~RUBY)
      def self.import(rows)
               ^^^^^^ `import` is divided into 3 commented steps — give each step a name, or delete the comment where the code already says it. See https://thoughtbot.com/ruby-science/extract-method.html
        # Parse
        parsed = parse(rows)
        # Validate
        validate(parsed)
        # Save
        save(parsed)
      end
    RUBY
  end

  it "counts comments inside blocks in the method" do
    expect_offense(<<~RUBY)
      def perform
          ^^^^^^^ `perform` is divided into 3 commented steps — give each step a name, or delete the comment where the code already says it. See https://thoughtbot.com/ruby-science/extract-method.html
        # Load the members
        members = Member.all

        members.each do |member|
          # Skip anyone already notified
          next if member.notified?

          # Notify the rest
          member.notify
        end
      end
    RUBY
  end

  it "does not register an offense for two commented steps" do
    expect_no_offenses(<<~RUBY)
      def perform(import)
        # Drop the header row
        rows = CSV.parse(import.file.download).drop(1)

        # Create the members
        rows.each { |row| Member.create!(name: row[0]) }
      end
    RUBY
  end

  it "counts consecutive comment lines as one block" do
    expect_no_offenses(<<~RUBY)
      def parse(upload)
        # The supplier signs the checksum file separately from the export,
        # so the export can't be trusted until they match.
        #
        # Verify before extracting anything.
        verify_checksums(upload)

        # Extract the rows
        extract(upload)
      end
    RUBY
  end

  it "does not count trailing comments" do
    expect_no_offenses(<<~RUBY)
      def total
        subtotal = items.sum(&:price) # in cents
        tax = subtotal * rate # rounded later
        subtotal + tax # still in cents
      end
    RUBY
  end

  it "does not count directive and magic comments" do
    expect_no_offenses(<<~RUBY)
      def perform
        # rubocop:disable Rails/SkipsModelValidations
        update_column(:state, "done")
        # rubocop:enable Rails/SkipsModelValidations

        # standard:disable Lint/UselessAssignment
        unused = 1
        # standard:enable Lint/UselessAssignment

        # :nodoc:
        # frozen_string_literal: true
        finish
      end
    RUBY
  end

  it "does not count empty comment lines on their own" do
    expect_no_offenses(<<~RUBY)
      def perform
        # Load
        load
        #
        run
        #
        finish
      end
    RUBY
  end

  it "does not count comments inside array and hash literals" do
    expect_no_offenses(<<~RUBY)
      def extract_sender(email)
        patterns = [
          # Gmail
          /^From: .* <(.+)>$/,
          # Outlook
          /^From: (.+)$/
        ]
        labels = {
          # Gmail
          gmail: "Gmail",
          # Outlook
          outlook: "Outlook"
        }
        patterns.find { |pattern| email.match?(pattern) }
      end
    RUBY
  end

  it "does not count comments in a nested method towards the outer one" do
    expect_offense(<<~RUBY)
      def outer
        # Only step
        define_helpers

        def inner
            ^^^^^ `inner` is divided into 3 commented steps — give each step a name, or delete the comment where the code already says it. See https://thoughtbot.com/ruby-science/extract-method.html
          # One
          one
          # Two
          two
          # Three
          three
        end
      end
    RUBY
  end

  it "does not count comment-like lines in a heredoc" do
    expect_no_offenses(<<~RUBY)
      def script
        # Build the script
        <<~SH
          # Install
          bundle install
          # Migrate
          rails db:migrate
          # Seed
          rails db:seed
        SH
      end
    RUBY
  end

  it "does not count comments outside the method" do
    expect_no_offenses(<<~RUBY)
      # Runs the import
      # in three steps
      def perform
        # Only step
        run
      end
      # After one
      # After two
    RUBY
  end

  context "with Max set to 3" do
    def cop_config
      {"Max" => 3}
    end

    it "allows three commented steps" do
      expect_no_offenses(<<~RUBY)
        def perform
          # One
          one
          # Two
          two
          # Three
          three
        end
      RUBY
    end
  end
end
