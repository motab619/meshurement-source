# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

# Sets the yearly plan's free trial in App Store Connect. Apple allows no
# edit of an introductory offer's length, so each territory's offer is
# deleted and created again. Dry run unless APPLY=1.
#   DURATION=ONE_MONTH (THREE_DAYS ONE_WEEK TWO_WEEKS ONE_MONTH TWO_MONTHS
#   THREE_MONTHS SIX_MONTHS ONE_YEAR), ONLY=USA limits it to one territory.
require "spaceship"
require "net/http"
require "json"

SUB_ID = "6824080012" # com.andybrunker.meshAnalyzer.pro.yearly
duration = ENV.fetch("DURATION", "ONE_MONTH")
apply = ENV["APPLY"] == "1"
only = ENV["ONLY"]
token = Spaceship::ConnectAPI::Token.create(
  key_id: ENV.fetch("ASC_KEY_ID"), issuer_id: ENV.fetch("ASC_ISSUER_ID"),
  filepath: File.expand_path(ENV.fetch("ASC_KEY_PATH")))

def call(token, klass, path, body = nil)
  uri = URI("https://api.appstoreconnect.apple.com#{path}")
  req = klass.new(uri)
  req["Authorization"] = "Bearer #{token.text}"
  if body
    req["Content-Type"] = "application/json"
    req.body = JSON.generate(body)
  end
  res = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |h| h.request(req) }
  [res.code.to_i, (JSON.parse(res.body) rescue {})]
end

_, io = call(token, Net::HTTP::Get,
  "/v1/subscriptions/#{SUB_ID}/introductoryOffers?include=territory&limit=200")
offers = (io["data"] || []).map do |o|
  { id: o["id"], territory: o.dig("relationships", "territory", "data", "id"),
    duration: o["attributes"]["duration"], mode: o["attributes"]["offerMode"] }
end
offers.select! { |o| o[:territory] == only } if only
todo = offers.reject { |o| o[:duration] == duration && o[:mode] == "FREE_TRIAL" }
puts "#{offers.size} offers, #{todo.size} to change to FREE_TRIAL #{duration}#{apply ? "" : " (dry run; APPLY=1 to change)"}"
puts "now: #{offers.map { |o| "#{o[:mode]}/#{o[:duration]}" }.tally}"
exit unless apply

failed = []
todo.each do |o|
  code, = call(token, Net::HTTP::Delete, "/v1/subscriptionIntroductoryOffers/#{o[:id]}")
  unless code == 204
    failed << "#{o[:territory]} delete HTTP #{code}"
    next
  end
  code, res = call(token, Net::HTTP::Post, "/v1/subscriptionIntroductoryOffers", {
    data: {
      type: "subscriptionIntroductoryOffers",
      attributes: { duration: duration, offerMode: "FREE_TRIAL", numberOfPeriods: 1 },
      relationships: {
        subscription: { data: { type: "subscriptions", id: SUB_ID } },
        territory: { data: { type: "territories", id: o[:territory] } },
      },
    },
  })
  failed << "#{o[:territory]} create HTTP #{code} #{res.dig("errors", 0, "detail")}" unless code == 201
end
puts failed.empty? ? "done: #{todo.size} territories" : "FAILED (#{failed.size}):\n#{failed.join("\n")}"
