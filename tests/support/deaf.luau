-- Buttons a finger cannot press: on a touch screen Roblox gives a tap to the topmost Active thing under it, so a frame
-- with `Active` on inside a button takes the tap from it. A mouse gets through, so nobody notices on a computer
-- (devforum.roblox.com/t/4044311). Buttons, text boxes and scroll areas within a button have presses of their own.
-- A question is a panel on a dark plate that is itself a button, the way out: there the panel is meant to keep the taps
-- from the plate. It is told by the buttons of its own that it holds; a rim or a picture has none.
--   deaf(root) -> { "path of the button: name of what takes its taps" }
return function(root)
	local found = {}
	local function walk(inst, button)
		local isa = inst._info.isa
		if isa.GuiButton then
			button = inst
		elseif
			isa.GuiObject
			and button
			and inst.Active
			and not isa.TextBox
			and not isa.ScrollingFrame
			and not inst:FindFirstChildWhichIsA("GuiButton", true)
		then
			table.insert(found, `{button:GetFullName()}: {inst.Name}`)
		end
		for _, child in inst:GetChildren() do
			walk(child, button)
		end
	end
	walk(root, nil)
	return found
end
