# 95% Wilson score interval for a binomial proportion (successes out of
# trials), reported as percentages rounded to four decimals. Bounds are
# clamped to 0..100 as a guard: the unrounded formula can step outside by
# about 1e-16 at 0% and 100%, which the four-decimal rounding already absorbs.
#
# It assumes independent trials with one fixed matching probability; selection
# bias, correlated or duplicate reviews make the real uncertainty larger.
class WilsonInterval
  METHOD = "wilson".freeze
  LEVEL = 0.95
  Z = 1.959963984540054 # two-sided 95% quantile of the standard normal

  def initialize(successes:, trials:)
    raise ArgumentError, "trials must be positive" unless trials.positive?
    raise ArgumentError, "successes must be within 0..trials" unless (0..trials).cover?(successes)

    @successes = successes
    @trials = trials
  end

  def lower_percent = percent(center - half_width)
  def upper_percent = percent(center + half_width)

  def to_h
    { method: METHOD, level: LEVEL, lower_percent: lower_percent, upper_percent: upper_percent }
  end

  private

  def share = @successes.fdiv(@trials)
  def z_squared_over_trials = Z**2 / @trials
  def denominator = 1 + z_squared_over_trials

  def center = (share + (z_squared_over_trials / 2)) / denominator

  def half_width
    Z * Math.sqrt((share * (1 - share) / @trials) + (z_squared_over_trials / (4 * @trials))) / denominator
  end

  def percent(proportion) = (proportion.clamp(0.0, 1.0) * 100).round(4)
end
