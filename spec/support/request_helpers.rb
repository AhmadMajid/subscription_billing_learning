module RequestSpecHelpers
  def sign_in(user)
    # Store the password before the user is saved (since password is not stored after save)
    # By default, our factory uses 'Password123!'
    post '/login', params: {
      email: user.email,
      password: 'Password123!'
    }, headers: { 'Host' => 'example.com' }
    puts "SIGN_IN: email=#{user.email}, response=#{response.status}"
    if response.status != 200
      puts "ERROR BODY: #{response.body[0..500]}"
    end
  end

  def sign_out
    delete '/logout'
  end

  def json_response
    JSON.parse(response.body)
  end
end

RSpec.configure do |config|
  config.include RequestSpecHelpers, type: :request
  
  # Set default host for all request specs
  config.before(:each, type: :request) do
    host! 'example.com'
  end
end
