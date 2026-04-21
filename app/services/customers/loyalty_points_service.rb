# frozen_string_literal: true

module Customers
  class LoyaltyPointsService
    INSUFFICIENT_POINTS_MESSAGE = "Insufficient loyalty points.".freeze

    # Default point values
    ACCOUNT_CREATED_POINTS = 5
    REVIEW_SUBMITTED_POINTS = 0
    FIRST_REVIEW_BONUS_POINTS = 5
    RESERVATION_CREATED_POINTS = 0
    RESERVATION_SEATED_POINTS = 0
    RECOMMENDATIONS_VIEWED_POINTS = 0

    # Centralized configuration for loyalty actions
    # This acts as our "enum" and registry.
    # points: default points (nil if dynamic)
    # logic: :once, :once_ever, :once_per_day, :always
    ACTION_CONFIG = {
      account_created: { points: ACCOUNT_CREATED_POINTS, logic: :once_ever, event: "customer_account_created" },
      voucher_redeemed: { points: nil, logic: :once, event: "voucher_redeemed" }, # points passed dynamically from spend
      review_submitted: { points: REVIEW_SUBMITTED_POINTS, logic: :once, event: "review_submitted" },
      first_review_bonus: { points: FIRST_REVIEW_BONUS_POINTS, logic: :once_ever, event: "first_review" },
      reservation_created: { points: RESERVATION_CREATED_POINTS, logic: :once, event: "reservation_created" },
      reservation_seated: { points: RESERVATION_SEATED_POINTS, logic: :once, event: "reservation_seated" },
      recommendations_viewed: { points: RECOMMENDATIONS_VIEWED_POINTS, logic: :once_per_day, event: "recommendations_viewed" }
    }.freeze

    def initialize(customer:)
      @customer = customer
    end

    # Single entry point for awarding points based on an action
    def trigger_action(action_name, source: nil, points: nil, metadata: {}, note: nil)
      config = ACTION_CONFIG[action_name.to_sym]
      return { success: false, message: "Unknown action: #{action_name}" } unless config

      # Allow overriding points, otherwise use config
      award_points = points || config[:points]

      # Skip if points is 0 or nil (effectively unsetting/disabling the action)
      if award_points.to_i <= 0
        return {
          success: true,
          message: "Action skipped (0 points)",
          loyalty_points: loyalty_points_payload(current_summary)
        }
      end

      case config[:logic]
      when :once_ever
        handle_once_ever(action_name, award_points, config, note, metadata)
      when :once
        handle_once(action_name, award_points, config, source, note, metadata)
      when :once_per_day
        handle_once_per_day(action_name, award_points, config, source, note, metadata)
      else
        handle_always(action_name, award_points, config, source, note, metadata)
      end
    end

    def earn_points(points:, source: nil, note: nil, metadata: {}, log: true, log_action_name: nil, log_action_description: nil)
      positive_points = normalize_positive_points(points)
      return invalid_points_result unless positive_points

      apply_change(
        transaction_type: "earned",
        points: positive_points,
        source: source,
        note: note,
        metadata: metadata,
        log: log,
        log_action_name: log_action_name,
        log_action_description: log_action_description
      ) do |summary|
        summary.current_points += positive_points
        summary.lifetime_earned_points += positive_points
      end
    end

    def earn_points_once(points:, event:, source: nil, note: nil, metadata: {}, log: true, log_action_name: nil, log_action_description: nil)
      normalized_event = event.to_s.strip
      return invalid_event_result if normalized_event.blank?

      transaction = existing_event_transaction(event: normalized_event, source: source)
      return duplicate_award_result(transaction) if transaction

      earn_points(
        points: points,
        source: source,
        note: note,
        metadata: metadata.merge("event" => normalized_event),
        log: log,
        log_action_name: log_action_name,
        log_action_description: log_action_description
      ).merge(awarded: true)
    end

    def earn_points_once_ever(points:, event:, note: nil, metadata: {}, log: true, log_action_name: nil, log_action_description: nil)
      normalized_event = event.to_s.strip
      return invalid_event_result if normalized_event.blank?

      transaction = existing_event_transaction(event: normalized_event)
      return duplicate_award_result(transaction) if transaction

      earn_points(
        points: points,
        note: note,
        metadata: metadata.merge("event" => normalized_event),
        log: log,
        log_action_name: log_action_name,
        log_action_description: log_action_description
      ).merge(awarded: true)
    end

    def earn_points_once_per_day(points:, event:, award_date:, source: nil, note: nil, metadata: {}, log: true, log_action_name: nil, log_action_description: nil)
      normalized_event = event.to_s.strip
      normalized_award_date = normalize_award_date(award_date)
      return invalid_event_result if normalized_event.blank?
      return invalid_award_date_result if normalized_award_date.blank?

      transaction = existing_daily_event_transaction(
        event: normalized_event,
        award_date: normalized_award_date,
        source: source
      )
      return duplicate_award_result(transaction) if transaction

      earn_points(
        points: points,
        source: source,
        note: note,
        metadata: metadata.merge(
          "event" => normalized_event,
          "award_date" => normalized_award_date
        ),
        log: log,
        log_action_name: log_action_name,
        log_action_description: log_action_description
      ).merge(awarded: true)
    end

    def redeem_points(points:, source: nil, note: nil, metadata: {})
      positive_points = normalize_positive_points(points)
      return invalid_points_result unless positive_points

      apply_change(
        transaction_type: "redeemed",
        points: positive_points,
        source: source,
        note: note,
        metadata: metadata
      ) do |summary|
        return insufficient_points_result if summary.current_points < positive_points

        summary.current_points -= positive_points
        summary.lifetime_redeemed_points += positive_points
      end
    end

    def expire_points(points:, source: nil, note: nil, metadata: {})
      positive_points = normalize_positive_points(points)
      return invalid_points_result unless positive_points

      apply_change(
        transaction_type: "expired",
        points: positive_points,
        source: source,
        note: note,
        metadata: metadata
      ) do |summary|
        return insufficient_points_result if summary.current_points < positive_points

        summary.current_points -= positive_points
        summary.lifetime_expired_points += positive_points
      end
    end

    def adjust_points(points_delta:, source: nil, note: nil, metadata: {})
      delta = normalize_integer(points_delta)
      return invalid_adjustment_result if delta.nil? || delta.zero?

      transaction_type = "adjusted"
      points = delta.abs

      apply_change(
        transaction_type: transaction_type,
        points: points,
        source: source,
        note: note,
        metadata: metadata.merge("points_delta" => delta)
      ) do |summary|
        return insufficient_points_result if delta.negative? && summary.current_points < delta.abs

        summary.current_points += delta
        summary.lifetime_earned_points += delta if delta.positive?
        summary.lifetime_redeemed_points += delta.abs if delta.negative?
      end
    end

    private

    attr_reader :customer

    # --- Action Handlers ---

    def handle_once_ever(action_name, points, config, note, metadata)
      earn_points_once_ever(
        points: points,
        event: config[:event],
        note: note || action_name.to_s.humanize,
        metadata: metadata,
        log: true,
        log_action_name: "loyalty_#{action_name}"
      )
    end

    def handle_once(action_name, points, config, source, note, metadata)
      earn_points_once(
        points: points,
        event: config[:event],
        source: source,
        note: note || action_name.to_s.humanize,
        metadata: metadata,
        log: true,
        log_action_name: "loyalty_#{action_name}"
      )
    end

    def handle_once_per_day(action_name, points, config, source, note, metadata)
      award_date = Time.use_zone(customer.restaurant.timezone) { Time.zone.today }
      earn_points_once_per_day(
        points: points,
        event: config[:event],
        award_date: award_date,
        source: source,
        note: note || action_name.to_s.humanize,
        metadata: metadata,
        log: true,
        log_action_name: "loyalty_#{action_name}"
      )
    end

    def handle_always(action_name, points, config, source, note, metadata)
      earn_points(
        points: points,
        source: source,
        note: note || action_name.to_s.humanize,
        metadata: metadata.merge("event" => config[:event]),
        log: true,
        log_action_name: "loyalty_#{action_name}"
      )
    end

    # --- Core Logic ---

    def apply_change(transaction_type:, points:, source:, note:, metadata:, log: true, log_action_name: nil, log_action_description: nil)
      result = nil

      Customer.transaction do
        customer.lock!
        summary = customer.customer_loyalty_point || customer.create_customer_loyalty_point!
        summary.lock!

        result = yield(summary)
        if result.is_a?(Hash) && result[:success] == false
          raise ActiveRecord::Rollback
        end

        summary.save!

        transaction = customer.customer_loyalty_point_transactions.create!(
          points: points,
          transaction_type: transaction_type,
          source: source,
          note: note,
          metadata: metadata
        )

        if log
          create_customer_log!(
            transaction_type: transaction_type,
            points: points,
            note: note,
            action_name: log_action_name,
            action_description: log_action_description
          )
        end

        result = success_result(summary: summary, transaction: transaction)
      end

      result
    end

    def create_customer_log!(transaction_type:, points:, note:, action_name: nil, action_description: nil)
      description = action_description.presence || "#{humanize_transaction_type(transaction_type)} #{points} loyalty points"
      description = "#{description}: #{note}" if action_description.blank? && note.present?

      customer.customer_logs.create!(
        action_name: action_name.presence || "loyalty_points_#{transaction_type}",
        action_description: description
      )
    end

    def humanize_transaction_type(transaction_type)
      case transaction_type
      when "earned"
        "Earned"
      when "redeemed"
        "Redeemed"
      when "expired"
        "Expired"
      else
        "Adjusted"
      end
    end

    def success_result(summary:, transaction:)
      {
        success: true,
        loyalty_points: loyalty_points_payload(summary),
        transaction: {
          id: transaction.id,
          points: transaction.points,
          transaction_type: transaction.transaction_type,
          note: transaction.note,
          metadata: transaction.metadata,
          created_at: transaction.created_at
        }
      }
    end

    def loyalty_points_payload(summary)
      {
        current_points: summary.current_points,
        lifetime_earned_points: summary.lifetime_earned_points,
        lifetime_redeemed_points: summary.lifetime_redeemed_points,
        lifetime_expired_points: summary.lifetime_expired_points
      }
    end

    def invalid_points_result
      { success: false, message: "points must be a positive integer" }
    end

    def invalid_event_result
      { success: false, message: "event is required" }
    end

    def invalid_award_date_result
      { success: false, message: "award_date is required" }
    end

    def invalid_adjustment_result
      { success: false, message: "points_delta must be a non-zero integer" }
    end

    def insufficient_points_result
      { success: false, message: INSUFFICIENT_POINTS_MESSAGE }
    end

    def normalize_positive_points(value)
      points = normalize_integer(value)
      return nil unless points&.positive?

      points
    end

    def normalize_integer(value)
      Integer(value)
    rescue ArgumentError, TypeError
      nil
    end

    def existing_event_transaction(event:, source: nil)
      scope = earned_transactions_scope.where("metadata ->> 'event' = ?", event)
      scope = scope.where(source: source) if source
      scope.order(created_at: :asc, id: :asc).first
    end

    def existing_daily_event_transaction(event:, award_date:, source: nil)
      scope = earned_transactions_scope
        .where("metadata ->> 'event' = ?", event)
        .where("metadata ->> 'award_date' = ?", award_date)
      scope = scope.where(source: source) if source
      scope.order(created_at: :asc, id: :asc).first
    end

    def duplicate_award_result(transaction)
      {
        success: true,
        awarded: false,
        loyalty_points: loyalty_points_payload(current_summary),
        transaction: {
          id: transaction.id,
          points: transaction.points,
          transaction_type: transaction.transaction_type,
          note: transaction.note,
          metadata: transaction.metadata,
          created_at: transaction.created_at
        }
      }
    end

    def current_summary
      customer.customer_loyalty_point || customer.build_customer_loyalty_point(
        current_points: 0,
        lifetime_earned_points: 0,
        lifetime_redeemed_points: 0,
        lifetime_expired_points: 0
      )
    end

    def find_summary
      customer.customer_loyalty_point || customer.create_customer_loyalty_point!
    end

    def earned_transactions_scope
      customer.customer_loyalty_point_transactions.where(transaction_type: "earned")
    end

    def normalize_award_date(value)
      case value
      when Date
        value.iso8601
      when Time, ActiveSupport::TimeWithZone
        value.to_date.iso8601
      else
        value.to_s.strip.presence
      end
    end
  end
end
