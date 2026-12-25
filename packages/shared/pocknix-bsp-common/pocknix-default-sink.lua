-- WirePlumber's best-node pick skips smart filters but a saved default does not, and the speaker DSP
-- is always available: once saved (Steam lists it as an output), headphones never became the default.
log = Log.open_topic ("s-pocknix-default")

SimpleEventHook {
  name = "pocknix/default-nodes-skip-smart-filters",
  before = { "default-nodes/find-selected-default-node", "default-nodes/find-stored-default-node",
             "default-nodes/find-best-default-node" },
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "select-default-node" },
    },
  },
  execute = function (event)
    local nodes = event:get_data ("available-nodes")
    nodes = nodes and nodes:parse ()
    if not nodes then
      return
    end
    local kept = {}
    for _, props in ipairs (nodes) do
      if props ["filter.smart"] ~= "true" then
        table.insert (kept, Json.Object (props))
      end
    end
    if #kept < #nodes then
      event:set_data ("available-nodes", Json.Array (kept))
    end
  end
}:register ()
