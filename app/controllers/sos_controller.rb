class SosController < ApplicationController
  allow_unauthenticated_access

  def show
    @crisis_lines = CrisisLine.active
  end
end
