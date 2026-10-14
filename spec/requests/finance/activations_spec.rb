require "rails_helper"

RSpec.describe "Finance activation", type: :request do
  let(:user) { create(:user) }

  before do
    load Rails.root.join("db/seeds/trackers.rb")
    sign_in(user)
  end

  it "turns finance on" do
    post finance_activation_path

    expect(response).to redirect_to(finance_path)
    expect(user).to be_finance_on
  end

  it "shows the notice as a toast" do
    post finance_activation_path
    follow_redirect!

    assert_select "#flash .toast.toast-notice[role=status][data-bs-autohide=true]",
      text: /Finance is on\./
    assert_select "#flash .toast-notice .bi-check-circle-fill"
    assert_select "#flash .toast-notice .btn-close:not(.btn-close-white)"
  end

  it "turns finance off" do
    Finance::Enable.call(user: user)

    delete finance_activation_path

    expect(response).to redirect_to(finance_path)
    expect(user).not_to be_finance_on
    expect(user.tracker_subscriptions.count).to eq(3)
  end
end
