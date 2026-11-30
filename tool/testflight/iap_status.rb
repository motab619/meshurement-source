# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
# Read-only: App Store Connect status of Meshurement's in-app purchases.
require "spaceship"
require "net/http"
require "json"
token = Spaceship::ConnectAPI::Token.create(
  key_id: ENV.fetch("ASC_KEY_ID"), issuer_id: ENV.fetch("ASC_ISSUER_ID"),
  filepath: File.expand_path(ENV.fetch("ASC_KEY_PATH")))
def get(token, path)
  uri = URI("https://api.appstoreconnect.apple.com#{path}")
  req = Net::HTTP::Get.new(uri)
  req["Authorization"] = "Bearer #{token.text}"
  res = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |h| h.request(req) }
  body = JSON.parse(res.body) rescue {}
  [res.code.to_i, body]
end
app = "6822128892"
code, groups = get(token, "/v1/apps/#{app}/subscriptionGroups?include=subscriptions")
puts "subscriptionGroups: HTTP #{code}"
(groups["data"] || []).each do |g|
  puts "group #{g["id"]} #{g["attributes"]["referenceName"]}"
  _, gl = get(token, "/v1/subscriptionGroups/#{g["id"]}/subscriptionGroupLocalizations")
  (gl["data"] || []).each { |l| a = l["attributes"]; puts "  group loc #{a["locale"]} name=#{a["name"].inspect} appName=#{a["customAppName"].inspect} state=#{a["state"]}" }
end
(groups["included"] || []).select { |i| i["type"] == "subscriptions" }.each do |s|
  a = s["attributes"]
  puts "subscription #{s["id"]} #{a["productId"]} name=#{a["name"].inspect} state=#{a["state"]} period=#{a["subscriptionPeriod"]} familySharable=#{a["familySharable"]}"
  _, l = get(token, "/v1/subscriptions/#{s["id"]}/subscriptionLocalizations")
  (l["data"] || []).each { |x| b = x["attributes"]; puts "  loc #{b["locale"]} #{b["name"].inspect} desc=#{b["description"].inspect} state=#{b["state"]}" }
  c, io = get(token, "/v1/subscriptions/#{s["id"]}/introductoryOffers?include=territory&limit=200")
  offers = io["data"] || []
  modes = offers.map { |o| "#{o["attributes"]["offerMode"]}/#{o["attributes"]["duration"]}/#{o["attributes"]["numberOfPeriods"]}" }.tally
  puts "  intro offers (HTTP #{c}): #{offers.size} territories #{modes}"
  c, sc = get(token, "/v1/subscriptions/#{s["id"]}/appStoreReviewScreenshot")
  puts "  review screenshot: HTTP #{c} #{sc.dig("data", "attributes", "assetDeliveryState", "state")}"
  c, av = get(token, "/v1/subscriptions/#{s["id"]}/subscriptionAvailability?include=availableTerritories&limit[availableTerritories]=50")
  puts "  availability: HTTP #{c} newTerritories=#{av.dig("data", "attributes", "availableInNewTerritories")} territories(first page)=#{(av.dig("data","relationships","availableTerritories","data") || []).size}"
  c, pr = get(token, "/v1/subscriptions/#{s["id"]}/prices?include=subscriptionPricePoint,territory&filter[territory]=USA")
  pp = (pr["included"] || []).find { |i| i["type"] == "subscriptionPricePoints" }
  puts "  US price: HTTP #{c} #{pp&.dig("attributes", "customerPrice")}"
end
code, iaps = get(token, "/v1/apps/#{app}/inAppPurchasesV2?limit=50")
puts "inAppPurchasesV2: HTTP #{code}"
(iaps["data"] || []).each do |i|
  a = i["attributes"]
  puts "iap #{i["id"]} #{a["productId"]} #{a["inAppPurchaseType"]} name=#{a["name"].inspect} state=#{a["state"]} familySharable=#{a["familySharable"]}"
  _, l = get(token, "/v2/inAppPurchases/#{i["id"]}/inAppPurchaseLocalizations")
  (l["data"] || []).each { |x| b = x["attributes"]; puts "  loc #{b["locale"]} #{b["name"].inspect} desc=#{b["description"].inspect} state=#{b["state"]}" }
  c, sc = get(token, "/v2/inAppPurchases/#{i["id"]}/appStoreReviewScreenshot")
  puts "  review screenshot: HTTP #{c} #{sc.dig("data", "attributes", "assetDeliveryState", "state")}"
  c, rn = get(token, "/v2/inAppPurchases/#{i["id"]}")
  puts "  review note: #{rn.dig("data", "attributes", "reviewNote").inspect}"
  c, oc = get(token, "/v2/inAppPurchases/#{i["id"]}/offerCodes") rescue nil
  puts "  offer codes endpoint: HTTP #{c} count=#{(oc && oc["data"] || []).size}"
end
c, v = get(token, "/v1/apps/#{app}/appStoreVersions?limit=5")
(v["data"] || []).each { |x| a = x["attributes"]; puts "appStoreVersion #{a["versionString"]} #{a["platform"]} state=#{a["appStoreState"] || a["appVersionState"]}" }
