require "capybara/rspec"

Capybara.register_driver :headless_chrome do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument("--headless=new")
  options.add_argument("--no-sandbox")
  options.add_argument("--disable-dev-shm-usage")
  options.add_argument("--window-size=1400,900")
  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

# remove once teamcapybara/capybara#2865 ships (chrome rejects origin "*")
module ClearStorageWithoutWildcardOrigin
  def reset!
    @reset_origin = reset_origin
    super
  end

  private

  def reset_origin
    @browser&.current_url&.slice(%r{\Ahttps?://[^/]+})
  rescue Selenium::WebDriver::Error::WebDriverError
    nil
  end

  def execute_cdp(cmd, params = {})
    return super unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super("Network.clearBrowserCookies")
    super(cmd, params.merge(origin: @reset_origin)) if @reset_origin
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ClearStorageWithoutWildcardOrigin)

Capybara.default_driver        = :rack_test
Capybara.javascript_driver     = :headless_chrome
Capybara.default_max_wait_time = 5
Capybara.server                = :puma, { Silent: true }
