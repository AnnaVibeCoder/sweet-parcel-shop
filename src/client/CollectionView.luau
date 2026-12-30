--!strict
-- The Collection window. It is empty for now, until there are new things to collect.

local Widgets = require(script.Parent.Widgets)

export type CollectionView = {
	setOpen: (boolean) -> (),
	isOpen: () -> boolean,
}

local CollectionView = {}

function CollectionView.new(parent: Instance): CollectionView
	local panel = Widgets.panel(
		"CollectionPanel",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(520, 280),
		parent
	)
	panel.Visible = false
	panel.ZIndex = 5
	local title =
		Widgets.label("Title", UDim2.fromOffset(16, 10), UDim2.new(1, -80, 0, 40), panel, 24)
	title.Font = Enum.Font.GothamBold
	title.Text = "Collection"
	Widgets.closeButton(panel)
	local note =
		Widgets.label("Empty", UDim2.fromOffset(40, 90), UDim2.new(1, -80, 0, 110), panel, 20)
	note.TextXAlignment = Enum.TextXAlignment.Center
	note.Text = "Nothing to collect yet.\nNew things are coming soon!"

	return {
		setOpen = function(open: boolean)
			panel.Visible = open
		end,
		isOpen = function(): boolean
			return panel.Visible
		end,
	}
end

return CollectionView
