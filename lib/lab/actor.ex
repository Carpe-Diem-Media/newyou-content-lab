defmodule Lab.Actor do
  @staff ~w(editor reviewer_en reviewer_af approver publisher)a
  @roles @staff ++ [:participant, :guest, :revoked, :worker]
  def get(key) do
    role = Enum.find(@roles, :guest, &(Atom.to_string(&1) == key))
    %{id: Atom.to_string(role), role: role}
  end

  def staff?(%{role: role}), do: role in @staff
  def staff?(_), do: false
  def choices, do: @roles -- [:worker]
end
