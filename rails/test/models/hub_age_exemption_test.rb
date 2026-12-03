require 'test_helper'

class HubAgeExemptionTest < ActiveSupport::TestCase
  setup do
    @user = users(:mary)
  end

  test 'unreviewed users are not exempt without payment history' do
    assert_exemption false
  end

  test 'explicit trust grants exemption without payment history' do
    @user.update!(spam_status: 'trusted')
    assert_exemption true
  end

  test 'paid subscription grants exemption even after cancellation' do
    create_subscription
    create_charge
    assert_exemption true

    @subscription.update!(status: 'canceled', ends_at: 1.day.ago)
    assert_exemption true
    assert_equal 'unreviewed', @user.reload.spam_status
  end

  test 'explicit spam assessments override payment history' do
    create_subscription
    create_charge
    %w[suspected confirmed].each do |status|
      @user.update!(spam_status: status)
      assert_exemption false
    end
  end

  test 'customer and subscription records alone do not grant exemption' do
    create_subscription
    assert_exemption false
  end

  test 'zero value charges do not grant exemption' do
    create_subscription
    create_charge(amount: 0)
    assert_exemption false
  end

  test 'payments unrelated to subscriptions do not grant exemption' do
    create_subscription
    create_charge(subscription: nil)
    assert_exemption false
  end

  test 'another users payments do not grant exemption' do
    create_subscription
    create_charge
    @user = users(:bobby)
    Pay::Charge.where(id: @user.pay_charges.select(:id)).delete_all
    assert_exemption false
  end

  private

  def assert_exemption(expected)
    assert_equal expected, @user.hub_age_exempt?
    assert_equal expected, User.hub_age_exempt.exists?(@user.id)
  end

  def create_subscription
    @customer = Pay::Stripe::Customer.create!(owner: @user, processor: 'stripe', processor_id: 'cus_hub_test')
    @subscription = Pay::Stripe::Subscription.create!(
      customer: @customer, name: 'default', processor_id: 'sub_hub_test',
      processor_plan: 'price_test', status: 'active', quantity: 1)
  end

  def create_charge(**attributes)
    Pay::Stripe::Charge.create!({ customer: @customer, subscription: @subscription,
      processor_id: 'ch_hub_test', amount: 800, currency: 'usd' }.merge(attributes))
  end
end
