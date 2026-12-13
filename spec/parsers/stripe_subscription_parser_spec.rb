require "rails_helper"

RSpec.describe StripeSubscriptionParser do
  subject(:parser) { described_class.new }

  include_context "with Stripe subscription builder"


  before do
    allow(Figaro.env).to receive_messages(
      stripe_price_pro_monthly: "price_monthly_test",
      stripe_price_pro_yearly: "price_yearly_test"
    )
  end

  it "maps the configured monthly price id to pro_monthly" do
    result = parser.call(build_stripe_subscription(price_id: "price_monthly_test"))

    expect(result[:plan]).to eq("pro_monthly")
  end

  it "maps the configured yearly price id to pro_yearly" do
    result = parser.call(build_stripe_subscription(price_id: "price_yearly_test"))

    expect(result[:plan]).to eq("pro_yearly")
  end

  it "maps a missing price id to free" do
    result = parser.call(build_stripe_subscription(price_id: nil))

    expect(result[:plan]).to eq("free")
  end

  it "maps to free when the subscription has no items" do
    sub = build_stripe_subscription(price_id: nil)
    allow(sub.items).to receive(:data).and_return([])

    result = parser.call(sub)

    expect(result[:plan]).to eq("free")
  end

  it "maps to free when the first item has no price" do
    sub = build_stripe_subscription(price_id: nil)
    allow(sub.items.data.first).to receive(:price).and_return(nil)

    result = parser.call(sub)

    expect(result[:plan]).to eq("free")
  end

  it "raises for an unknown price id" do
    expect {
      parser.call(build_stripe_subscription(price_id: "price_unknown"))
    }.to raise_error(StripeSubscriptionParser::UnknownPriceError, "Unknown Stripe price id: price_unknown")
  end

  it "converts unix timestamps to zoned times" do
    timestamp = 2.days.from_now.to_i
    result = parser.call(build_stripe_subscription(price_id: nil, current_period_end: timestamp))

    expect(result[:current_period_end_at]).to be_within(1.second).of(Time.zone.at(timestamp))
  end

  it "reads the current period end from the first subscription item" do
    timestamp = 30.days.from_now.to_i
    subscription = Stripe::Subscription.construct_from(
      id: "sub_test",
      object: "subscription",
      status: "active",
      items: { object: "list", data: [ { id: "si_test", object: "subscription_item", current_period_end: timestamp } ] }
    )

    result = parser.call(subscription)

    expect(result[:current_period_end_at]).to be_within(1.second).of(Time.zone.at(timestamp))
  end

  it "sets the current period end to nil when the item has none" do
    result = parser.call(build_stripe_subscription(price_id: nil, current_period_end: nil))

    expect(result[:current_period_end_at]).to be_nil
  end

  it "sets the current period end to nil when the subscription has no items" do
    sub = build_stripe_subscription(price_id: nil, current_period_end: 2.days.from_now.to_i)
    allow(sub.items).to receive(:data).and_return([])

    result = parser.call(sub)

    expect(result[:current_period_end_at]).to be_nil
  end
end
