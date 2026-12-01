# Offset pagination for list endpoints through Pagy.
#
# Callers keep the existing list contract. Clients send +page+ and +per_page+.
# The response meta uses those names, along with +total_count+ and +total_pages+.
module Paginates
  include Pagy::Method

  # Paginates a scope with the page and per_page from the current params.
  #
  # A missing or non-positive page is treated as page 1. A missing or
  # non-positive per_page uses the configured default. A larger per_page is
  # reduced to the configured maximum. A page past the last page yields an
  # empty record set and still reports the requested page number.
  #
  # @param scope [ActiveRecord::Relation]
  # @return [Array(Pagy, ActiveRecord::Relation)] the pagy object and the relation limited to that page
  def paginate(scope)
    pagy(:offset, scope, request: { params: pagination_params })
  end

  # Builds the list metadata for one paginated result.
  #
  # An empty scope reports +total_pages+ as 0.
  #
  # @param pagy [Pagy]
  # @return [Hash] page, per_page, total_count, and total_pages
  def pagination_meta(pagy)
    {
      page: pagy.page,
      per_page: pagy.limit,
      total_count: pagy.count,
      total_pages: pagy.count.zero? ? 0 : pagy.pages
    }
  end

  private

  def pagination_params
    raw = params.respond_to?(:to_unsafe_h) ? params.to_unsafe_h : params.to_h
    raw.transform_keys(&:to_s)
  end
end
