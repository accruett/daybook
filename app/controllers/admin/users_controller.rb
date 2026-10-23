module Admin
  class UsersController < AdminController
    PER_PAGE = 50

    def index
      @count = User.count
      @pages = [ (@count / PER_PAGE.to_f).ceil, 1 ].max
      @page = params[:page].to_i.clamp(1, @pages)
      @users = User.order(created_at: :desc, id: :desc)
        .offset((@page - 1) * PER_PAGE).limit(PER_PAGE)
    end
  end
end
