module Api
  module V1
    # GET /api/v1/keyword-density?app_id=&start_date=&end_date=&keyword_term= (alias: term)
    # 200 with the counts and density, or 400 with { errors: { param: [messages] } }.
    class KeywordDensitiesController < ActionController::API
      def show
        # An explicit allowlist, not params.permit/expect: permit drops array and
        # object values silently and expect fails without field errors, but the
        # contract rejects them per field ("must be a single value"). Nothing is
        # mass-assigned to a model; KeywordDensityParams accepts only strings.
        query = KeywordDensityParams.new(KeywordDensityParams::NAMES.index_with { |name| params[name] })
        return render(json: { errors: query.errors.to_hash }, status: :bad_request) if query.invalid?

        render json: query.to_h.merge(KeywordDensity.for(query).to_h)
      end
    end
  end
end
