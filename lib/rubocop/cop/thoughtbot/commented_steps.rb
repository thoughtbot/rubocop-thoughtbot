# frozen_string_literal: true

module RuboCop
  module Cop
    module Thoughtbot
      # Checks for methods divided into steps by comments: more than `Max`
      # separate comment blocks inside one method body (three or more by
      # default).
      #
      # A comment that labels a section of a method is a method waiting for
      # a name. Extract the section and name the method after what the
      # comment says, or, if the code already says it, delete the comment.
      # Ruby Science lists "comments within method bodies" and "more than one
      # comment per method" as symptoms, with Extract Method and Introduce
      # Explaining Variable as the cures.
      #
      # The cop counts rather than judges. A single comment explaining _why_
      # is a comment doing its job, and no cop can tell it from one restating
      # _what_. Three labelled sections means three methods either way.
      #
      # Only own-line comments count. Consecutive comment lines are one block,
      # so a paragraph of prose counts once. These don't count:
      #
      # * trailing comments (`total = 0 # in cents`)
      # * directives and magic comments (`# rubocop:disable`, `# :nodoc:`)
      # * comments inside an array or hash literal, which label data rather
      #   than steps
      # * comments inside a nested `def`, which is checked on its own
      #
      # Files under `db/` are excluded by default. Migrations run once and are
      # never refactored, and seed files are data written out as code.
      #
      # See https://thoughtbot.com/ruby-science/comments.html and
      # https://thoughtbot.com/ruby-science/extract-method.html
      #
      # @example
      #   # bad
      #   def perform(import)
      #     # Drop the header row
      #     rows = CSV.parse(import.file.download).drop(1)
      #
      #     # A row with no email can't become a member
      #     rows = rows.select { |row| row[2].present? }
      #
      #     # Create the members
      #     rows.each do |row|
      #       Member.create!(name: row[0], email: row[2])
      #     end
      #   end
      #
      #   # good
      #   def perform(import)
      #     member_rows(import).each do |row|
      #       create_member(row)
      #     end
      #   end
      #
      #   private
      #
      #   def member_rows(import)
      #     CSV.parse(import.file.download).drop(1).select { |row| row[2].present? }
      #   end
      #
      #   def create_member(row)
      #     Member.create!(name: row[0], email: row[2])
      #   end
      #
      #   # good - one comment explaining why
      #   def import(upload)
      #     # The supplier signs the checksum file separately from the export,
      #     # so the export can't be trusted until they match.
      #     verify_checksums(upload)
      #     extract(upload)
      #   end
      #
      #   # good - the comments label data, not steps
      #   def extract_sender(email)
      #     patterns = [
      #       # Gmail
      #       /^From: .* <(.+)>$/,
      #       # Outlook
      #       /^From: (.+)$/,
      #       # Apple Mail
      #       /^On .* (.+) wrote:$/
      #     ]
      #     patterns.find { |pattern| email.match?(pattern) }
      #   end
      #
      class CommentedSteps < Base
        MSG = "`%<name>s` is divided into %<count>d commented steps — give each " \
              "step a name, or delete the comment where the code already says it. " \
              "See https://thoughtbot.com/ruby-science/extract-method.html"

        DIRECTIVE = /\A#\s*(?:rubocop|standard)\s*:|\A#\s*:\w+:/

        exclude_limit "Max"

        def on_def(node)
          return unless node.body

          count = commented_steps(node).size
          return if count <= max

          self.max = count
          add_offense(node.loc.name, message: format(MSG, name: node.method_name, count: count))
        end
        alias_method :on_defs, :on_def

        private

        def max
          cop_config.fetch("Max", 2)
        end

        def commented_steps(node)
          comment_blocks(node).select { |block| block.any? { |comment| label?(comment) } }
        end

        def comment_blocks(node)
          ignored = ignored_ranges(node)
          comments = own_line_comments(node).reject do |comment|
            ignored.any? { |range| range.contains?(comment.source_range) }
          end

          comments.chunk_while { |previous, comment| comment.loc.line == previous.loc.last_line + 1 }
        end

        def own_line_comments(node)
          processed_source.each_comment_in_lines(node.first_line...node.last_line).select do |comment|
            processed_source.lines[comment.loc.line - 1][0...comment.loc.column].strip.empty?
          end
        end

        # Nested methods are checked on their own, and comments in literals
        # label the elements of a list rather than steps of the method.
        def ignored_ranges(node)
          node.each_descendant(:any_def, :array, :hash).map(&:source_range)
        end

        def label?(comment)
          text = comment.text
          return false if text.match?(DIRECTIVE)
          return false if MagicComment.parse(text).any?

          !text.delete_prefix("#").strip.empty?
        end
      end
    end
  end
end
