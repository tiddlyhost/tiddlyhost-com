require 'test_helper'

class HubControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:bobby)
    @site = sites(:mysite)
  end

  test 'young accounts are excluded from all Hub views until eligible' do
    Settings.stubs(:hub_minimum_account_age_days).returns(90)
    @user.update!(spam_status: 'suspected')
    @site.update!(tag_list: 'campaign-tag', allow_public_clone: true)

    ['/hub', '/hub/user/bobby', '/hub/tag/campaign-tag', '/hub?t=1'].each do |path|
      get path
      assert_response :success
      assert_site_not_visible
    end
    refute_includes HubQuery.most_used_tags, 'campaign-tag'
    assert @site.reload.is_searchable?

    @user.update!(created_at: 91.days.ago)
    get '/hub'
    assert_site_visible
    assert_includes HubQuery.most_used_tags, 'campaign-tag'
  end

  test 'hub index' do
    get '/hub'
    assert_response :success
    assert_site_visible

    # Make it not searchable
    @site.update(is_searchable: false)
    get '/hub'
    assert_response :success
    assert_site_not_visible
  end

  test 'hub tag urls' do
    get '/hub/tag/bananas'
    assert_response :success
    assert_site_not_visible

    @site.tag_list.add('bananas')
    @site.save!
    get '/hub/tag/bananas'
    assert_response :success
    assert_site_visible
  end

  test 'hub user urls' do
    get '/hub/user/bobby'
    assert_response :success
    assert_site_visible

    # Make it not searchable
    @site.update(is_searchable: false)
    get '/hub/user/bobby'
    assert_response :success
    assert_site_not_visible
  end

  test 'a non existent user' do
    get '/hub/user/doesntexist'
    assert_redirected_to '/explore'
  end

  test 'bogus sort values' do
    get '/hub?s=bogus'
    assert_response :success
  end

  def assert_site_visible(site = @site)
    assert_select(".hub .site##{site.name}", count: 1)
  end

  def assert_site_not_visible(site = @site)
    assert_select(".hub .site##{site.name}", count: 0)
  end
end
