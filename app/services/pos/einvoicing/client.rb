# frozen_string_literal: true

require "net/http"

module Pos
  module Einvoicing
    class Client
      # The document did not reach LHDN, so it is safe to send again.
      class NotSent < StandardError; end
      # LHDN answered and refused.
      class Refused < StandardError; end
      # No answer. LHDN may or may not have the document.
      class Unknown < StandardError; end

      HOSTS = {
        "sandbox" => "preprod-api.myinvois.hasil.gov.my",
        "production" => "api.myinvois.hasil.gov.my"
      }.freeze
      NETWORK_ERRORS = [ SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, EOFError, IOError ].freeze

      def self.portal_url(environment)
        environment == "production" ? "https://myinvois.hasil.gov.my" : "https://preprod.myinvois.hasil.gov.my"
      end

      def initialize(profile)
        @profile = profile
      end

      def submit(internal_id, document)
        json = document.to_json
        request(Net::HTTP::Post, "/api/v1.0/documentsubmissions", body: {
          documents: [ {
            format: "JSON", document: Base64.strict_encode64(json), documentHash: Digest::SHA256.hexdigest(json),
            codeNumber: internal_id
          } ]
        })
      end

      def details(uuid)
        request(Net::HTTP::Get, "/api/v1.0/documents/#{uuid}/details")
      end

      def cancel(uuid, reason)
        request(Net::HTTP::Put, "/api/v1.0/documents/state/#{uuid}/state", body: { status: "cancelled", reason: reason })
      end

      # Finds a document whose answer was lost.
      def find_sent(internal_id, sent_at)
        query = {
          submissionDateFrom: (sent_at - 2.minutes).utc.iso8601, submissionDateTo: [ sent_at + 30.minutes, Time.current ].min.utc.iso8601,
          invoiceDirection: "Sent", pageSize: 100
        }
        Array(request(Net::HTTP::Get, "/api/v1.0/documents/search?#{query.to_query}")["result"])
          .find { |document| document["internalId"] == internal_id }
      end

      private

      def request(verb, path, body: nil)
        message = verb.new(path, "Accept" => "application/json", "Content-Type" => "application/json", "Authorization" => "Bearer #{token}")
        message.body = body.to_json if body
        response = perform(message)
        raise NotSent, "LHDN is busy. It will be sent again." if response.is_a?(Net::HTTPTooManyRequests)
        raise NotSent, "LHDN refused the login. Check the Client ID and secret." if response.is_a?(Net::HTTPUnauthorized)
        raise Refused, error_message(response) if response.is_a?(Net::HTTPClientError)
        raise Unknown, "LHDN answered with status #{response.code}." unless response.is_a?(Net::HTTPSuccess)

        parse(response)
      rescue *NETWORK_ERRORS => e
        raise Unknown, "Could not reach LHDN: #{e.class}"
      end

      def token
        @token ||= begin
          message = Net::HTTP::Post.new("/connect/token")
          message.set_form_data(
            client_id: @profile.client_id, client_secret: @profile.client_secret,
            grant_type: "client_credentials", scope: "InvoicingAPI"
          )
          response = perform(message)
          unless response.is_a?(Net::HTTPSuccess)
            raise NotSent, "LHDN refused the login (status #{response.code}). Check the Client ID and secret."
          end

          parse(response).fetch("access_token")
        rescue *NETWORK_ERRORS => e
          raise NotSent, "Could not reach LHDN: #{e.class}"
        end
      end

      def perform(message)
        Net::HTTP.start(HOSTS.fetch(@profile.environment), 443, use_ssl: true, open_timeout: 10, read_timeout: 30) do |http|
          http.request(message)
        end
      end

      def parse(response)
        JSON.parse(response.body.presence || "{}")
      rescue JSON::ParserError
        raise Unknown, "LHDN sent an answer that could not be read."
      end

      def error_message(response)
        error = parse(response)["error"]
        self.class.describe(error) || "LHDN refused the request (status #{response.code})."
      rescue Unknown
        "LHDN refused the request (status #{response.code})."
      end

      # LHDN nests the useful message under details.
      def self.describe(error)
        return error.presence if error.is_a?(String)
        return unless error.is_a?(Hash)

        details = Array(error["details"]).filter_map { |detail| describe(detail) }
        details.any? ? details.uniq.join(" ") : error["message"].presence || error["error"].presence
      end
    end
  end
end
