require 'test_helper'

class HubEligibilityTest < ActiveSupport::TestCase
  setup do
    Settings.stubs(:hub_minimum_account_age_days).returns(90)
    @user = users(:mary)
    @site = sites(:mysite)
    @site.update_columns(user_id: @user.id, is_private: false, is_searchable: true)
  end

  test 'eligibility begins at the age boundary' do
    travel_to Time.current do
      @user.update!(created_at: 90.days.ago + 1.second)
      assert_eligibility false
      @user.update!(created_at: 90.days.ago)
      assert_eligibility true
      @user.update!(created_at: 91.days.ago)
      assert_eligibility true
    end
  end

  test 'trusted users bypass age but still need a public searchable site' do
    @user.update!(spam_status: 'trusted')
    assert_eligibility true
    @site.update!(is_private: true)
    refute @site.hub_listed?
    refute Site.for_hub.exists?(@site.id)
    @site.update!(is_private: false, is_searchable: false)
    refute @site.hub_listed?
  end

  test 'classification is not an age-independent ban' do
    @user.update!(created_at: 91.days.ago, spam_status: 'confirmed')
    assert_eligibility true
  end

  test 'zero day threshold allows newly created accounts' do
    Settings.stubs(:hub_minimum_account_age_days).returns(0)
    assert_eligibility true
  end

  test 'cannot enable searchability but can edit existing opted-in sites' do
    assert @site.update(description: 'Still editable')
    assert @site.reload.is_searchable?
    refute @site.hub_listed?
    assert @site.update(is_searchable: false)
    refute @site.update(is_searchable: true)
    assert @site.errors[:is_searchable].any?
  end

  test 'cannot create a searchable site while ineligible' do
    site = Site.new(name: 'too-soon', user: @user, empty: empties(:classic), is_searchable: true)
    refute site.valid?
    assert site.errors[:is_searchable].any?
  end

  test 'legacy tiddlyspot listings are unaffected' do
    site = TspotSite.first
    site.update!(user: @user, is_private: false, is_searchable: true)
    assert site.hub_listed?
    assert TspotSite.for_hub.exists?(site.id)
  end

  private

  def assert_eligibility(expected)
    assert_equal expected, @user.hub_eligible?
    assert_equal expected, User.hub_eligible.exists?(@user.id)
    assert_equal expected, @site.reload.hub_listed?
    assert_equal expected, Site.for_hub.exists?(@site.id)
  end
end
