-- Hunter MRAP: inventory-window button icon for the tool storage (vanilla tool cabinet icon).
require "Definitions/ContainerButtonIcons"

if ContainerButtonIcons and ContainerButtonIcons.toolcabinet then
    ContainerButtonIcons.JVPToolStorage = ContainerButtonIcons.toolcabinet
end
