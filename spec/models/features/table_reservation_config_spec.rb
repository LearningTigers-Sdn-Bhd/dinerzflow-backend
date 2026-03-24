# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Features::TableReservationConfig do
  describe '#shift_config' do
    let(:config_hash) { {} }
    let(:instance) { described_class.new(config_hash) }

    context 'with empty config' do
      it 'returns default lunch config' do
        expect(instance.shift_config(:lunch)).to eq({ start_hour: 11, end_hour: 17, duration_mins: 60 })
      end

      it 'returns default dinner config' do
        expect(instance.shift_config(:dinner)).to eq({ start_hour: 17, end_hour: 24, duration_mins: 75 })
      end

      it 'returns nil for breakfast (requires explicit config)' do
        expect(instance.shift_config(:breakfast)).to be_nil
      end
    end

    context 'with custom boundaries' do
      let(:config_hash) do
        {
          "shift_boundaries" => {
            "lunch_start_hour" => "12:00",
            "lunch_end_hour" => "16:00"
          }
        }
      end

      it 'uses custom boundaries for lunch' do
        expect(instance.shift_config(:lunch)[:start_hour]).to eq(12)
        expect(instance.shift_config(:lunch)[:end_hour]).to eq(16)
      end
    end

    context 'with custom periods' do
      let(:config_hash) do
        {
          "period" => {
            "lunch" => 90
          }
        }
      end

      it 'uses custom period for lunch' do
        expect(instance.shift_config(:lunch)[:duration_mins]).to eq(90)
      end
    end

    context 'with breakfast' do
      let(:config_hash) do
        {
          "open_hour" => "08:00",
          "shift_boundaries" => {
            "breakfast_end_hour" => "11:30"
          },
          "period" => {
            "breakfast" => 30
          }
        }
      end

      it 'returns breakfast config' do
        expect(instance.shift_config(:breakfast)).to eq({ start_hour: 8.0, end_hour: 11.5, duration_mins: 30 })
      end
    end
  end

  describe 'validations' do
    it 'is valid with empty config' do
      expect(described_class.new({})).to be_valid
    end

    it 'is invalid with bad hour format' do
      config = described_class.new({ "open_hour" => "8 AM" })
      expect(config).not_to be_valid
      expect(config.errors[:config]).to include("open_hour must be in HH:MM format")
    end

    it 'is invalid with non-positive duration' do
      config = described_class.new({ "period" => { "lunch" => 0 } })
      expect(config).not_to be_valid
      expect(config.errors[:config]).to include("period.lunch must be a positive integer (minutes)")
    end
  end

  describe '#calculate_end_time' do
    let(:config_hash) do
      {
        "period" => {
          "lunch" => 90,
          "dinner" => 120
        },
        "shift_boundaries" => {
          "lunch_start_hour" => "11:00",
          "lunch_end_hour" => "17:00",
          "dinner_start_hour" => "17:00",
          "dinner_end_hour" => "24:00"
        }
      }
    end
    let(:instance) { described_class.new(config_hash) }

    it 'calculates lunch end time' do
      start_time = Time.zone.parse("2026-03-16 12:00:00")
      expected_end = start_time + 90.minutes
      expect(instance.calculate_end_time(start_time)).to eq(expected_end)
    end

    it 'calculates dinner end time' do
      start_time = Time.zone.parse("2026-03-16 19:00:00")
      expected_end = start_time + 120.minutes
      expect(instance.calculate_end_time(start_time)).to eq(expected_end)
    end

    it 'handles string input' do
      start_time_str = "2026-03-16 12:00:00"
      expected_end = Time.zone.parse(start_time_str) + 90.minutes
      expect(instance.calculate_end_time(start_time_str)).to eq(expected_end)
    end

    it 'falls back to lunch period from config if not in a shift' do
      # Note: shift_for returns nil if not within shift hours
      # But our code says `shift_name = shift_for(parsed_start) || :lunch`
      # So if it's outside shift hours, it defaults to :lunch (90 mins from config)
      start_time = Time.zone.parse("2026-03-16 04:00:00") # Early morning, no shift
      expected_end = start_time + 90.minutes
      expect(instance.calculate_end_time(start_time)).to eq(expected_end)
    end
  end
end
