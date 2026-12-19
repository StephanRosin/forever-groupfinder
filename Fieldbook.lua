local ADDON, ns = ...
local L, C, S = ns.L, ns.Controls, ns.Settings.Get
local Book = {}
ns.Fieldbook = Book

-- Local preview. Only the active profile / theme opts in once. A subsequent
-- selection in Window > Layout must survive /reload, including the old default.
ns.On("PLAYER_LOGIN", function()
    local account = ns.AccountDB()
    if ns.freshInstall or account.fieldbookPreview then return end
    account.fieldbookPreview = ns.Layouts.Current()
    ns.Settings.Set("layout", "FIELDBOOK")
end)

local PAD, GAP = 8, 6
local function place(widget, parent, x, y, w, h)
    widget:ClearAllPoints()
    widget:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    if w then widget:SetWidth(w) end
    if h then widget:SetHeight(h) end
    widget:Show()
end

-- Keep the theme's hue. Dark header inks (e.g. paper) need more light
-- against the dark surface used for search controls in all layouts.
function Book.Accent()
    local tones = ns.Themes.IconTones()
    local c = tones and tones.on or ns.Themes.Accent() or S("headerColor")
    local lift = math.max(0, 0.64 - (0.3 * c[1] + 0.6 * c[2] + 0.1 * c[3]))
    return { math.min(1, c[1] + lift), math.min(1, c[2] + lift), math.min(1, c[3] + lift) }
end

local function tab(parent, index)
    local b = CreateFrame("Button", nil, parent)
    b.label = C.Text(b, "small")
    b.label.sizeKey = "buttonTextSize"
    b.label:SetPoint("CENTER")
    b.label:SetJustifyH("CENTER")
    b.fill = b:CreateTexture(nil, "BACKGROUND")
    b.fill:SetAllPoints()
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetPoint("BOTTOMLEFT")
    b.line:SetPoint("BOTTOMRIGHT")
    b.line:SetHeight(2)
    b:SetScript("OnClick", function(self)
        if self.id ~= S("category") then
            ns.Side.SetCategory(self.id)
        else
            ns.Layouts.TogglePopup(ns.Window.Frame())
        end
    end)
    b:SetScript("OnEnter", function(self)
        self.fill:SetAlpha(0.32)
        C.Tooltip(self, self.name .. "\n" .. L.TIP_CATEGORY)
    end)
    b:SetScript("OnLeave", function(self)
        self.fill:SetAlpha(self.active and 0.21 or 0.045)
        GameTooltip:Hide()
    end)
    parent.tabs[index] = b
    return b
end

function Book.Create(f)
    local book = CreateFrame("Frame", nil, f)
    book:SetAllPoints()
    f.book = book
    book.tabs = {}
    book.need = C.Text(book, "small")
    book.need.sizeKey = "buttonTextSize"
    book.need:SetJustifyH("RIGHT")
    book.filters = C.Chip(book, { icon = "Filter", tip = function() return L.BOOK_FILTERS end, onClick = function()
        book.expanded = not book.expanded
        if not book.expanded then f.filters.text:ClearFocus() end
        ns.Window.Arrange()
        ns.Window.RenderList()
    end })
end

local function categories(book, width, y, accent)
    local cats = ns.Activities.Categories()
    local n = #cats
    for i = n + 1, #book.tabs do book.tabs[i]:Hide() end
    if n == 0 then return y end
    local h = math.max(29, C.ChipHeight() + 7, S("buttonTextSize") + 10)
    local total = 0
    for i, cat in ipairs(cats) do
        local b = book.tabs[i] or tab(book, i)
        b.id, b.name, b.active = cat.id, cat.name, cat.id == S("category")
        C.Restyle(b.label, b.active and accent or C.TEXT)
        b.label:SetWidth(0)
        b.label:SetText(cat.name)
        b.natural = math.ceil(b.label:GetStringWidth()) + 20
        total = total + b.natural
        b.fill:SetColorTexture(accent[1], accent[2], accent[3])
        b.fill:SetAlpha(b.active and 0.21 or 0.045)
        b.line:SetColorTexture(accent[1], accent[2], accent[3])
        b.line:SetShown(b.active)
    end
    local x = 0
    for i = 1, n do
        local b = book.tabs[i]
        local w = math.floor(b.natural + (width - total) / n)
        if total > width then w = math.floor(width * b.natural / total) end
        if i == n then w = width - x end
        b.label:SetWidth(w - 6)
        place(b, book, PAD + x, y, w - 1, h)
        x = x + w
    end
    return y + h + GAP
end

local function target(f, width, y, queueRow, accent)
    local a, book, search = f.activity, f.book, f.refresh
    local h = math.max(C.ButtonHeight() + 6, S("activitySize") + 8, C.ChipHeight())
    local solo = not (IsInGroup and IsInGroup())
    local queue = solo and f.folded
    local rest = width - search:GetWidth() - GAP
    local aw = math.min(rest, math.floor(width * 0.36))
    a.label.styleName, a.label.sizeKey = "activity", nil
    C.Restyle(a.label, accent)
    a.label:SetWidth(aw - 32)
    place(a, f, PAD, y, aw, h)
    place(search, f, PAD + width - search:GetWidth(), y + math.floor((h - search:GetHeight()) / 2))
    local space = rest - aw - GAP
    local need = not solo and ns.ListingPanel.LeaderText()
    book.need:SetShown(need and true or false)
    if need then
        C.Restyle(book.need, C.TEXT)
        book.need:SetText(need)
        book.need:SetWidth(0)
        if book.need:GetStringWidth() > space - GAP then
            place(book.need, book, PAD, y + h + GAP, width, h)
            f.queue:Hide()
            return y + 2 * (h + GAP)
        end
        place(book.need, book, PAD + aw + GAP, y, space - GAP, h)
    end
    if queue then
        local qh = math.max(C.ChipHeight(), S("buttonTextSize") + 4)
        local top = y + math.floor((h - qh) / 2)
        local bottom = queueRow(f, PAD + aw + GAP, top, space, true)
        if bottom > top + qh then
            return queueRow(f, PAD, y + h + GAP, width, true) + GAP
        end
    else
        f.queue:Hide()
    end
    return y + h + GAP
end

local function toolbar(f, width, y)
    local W, book = ns.Window, f.book
    local groups, players = #W.Built().groups, #W.Built().players
    local counts = { GROUP = groups, PLAYER = players, ALL = groups + (S("showPlayers") and players or 0) }
    local items = {}
    for _, key in ipairs({ "GROUP", "PLAYER", "ALL" }) do
        local b = f.views[key]
        b:SetLabel(L["VIEW_" .. key] .. " (" .. counts[key] .. ")")
        b:SetOn(key == W.View())
        b:Fit()
        items[#items + 1] = b
    end
    local room = f.filters.chips.room
    if room:IsShown() then
        room:Fit()
        items[#items + 1] = room
    end
    local role = f.filters.chips.role
    if role:IsShown() then
        local key = W.RoleFilter()
        role:SetLabel(key and L.PLAYER_ROLE_CHOICE:format(L[ns.Roles.LABEL[key]]) or L.PLAYER_FILTER)
        role:SetOn(key ~= nil)
        role:Fit()
        items[#items + 1] = role
    end
    local low = W.LowCount()
    f.safe:SetLabel(L.HIDE_LOW .. (low > 0 and " (" .. low .. ")" or ""))
    f.safe:SetChecked(S("hideLowRatings"))
    f.safe:Fit()
    local n = #S("languages") + #S("playstyles")
    for _, key in ipairs({ "filterLevelFits", "hideSeen", "hideClassTaken" }) do
        if S(key) then n = n + 1 end
    end
    if (f.filters.text:GetText() or "") ~= "" then n = n + 1 end
    local size = math.min(18, C.ChipHeight() - 3)
    book.filters.icon:SetSize(size, size)
    book.filters:SetLabel(n > 0 and tostring(n) or "")
    book.filters:SetOn(book.expanded or n > 0)
    book.filters:Fit()
    local h = math.max(C.ChipHeight(), S("buttonTextSize") + 4)
    local offset = 0
    for _, b in ipairs(items) do
        if offset + b:GetWidth() > width then y, offset = y + h + 3, 0 end
        place(b, f, PAD + offset, y)
        offset = offset + b:GetWidth() + GAP
    end
    local right = PAD + width - book.filters:GetWidth()
    local left = right - GAP - f.safe:GetWidth()
    if left < PAD + offset then y = y + h + 3 end
    place(f.safe, f, left, y)
    place(book.filters, book, right, y)
    return y + h + GAP
end

function Book.Summary(f)
    local text = f.listing.status:GetText() or ""
    if ns.ListingPanel.Warning() then text = L.EXPIRY_WARNING .. "   " .. text end
    f.summary:SetText(text)
    C.Restyle(f.summary, ns.ListingPanel.Warning() and C.RED or C.TEXT)
    f.summary:SetShown(f.folded or ns.ListingPanel.Warning())
end

function Book.Arrange(f, width, height, top, queueRow)
    local inner = width - 2 * PAD
    f.listWidth = inner
    ns.ThemeArt.Watermark(f, 0, width)
    local listingH = ns.ListingPanel.Layout(inner)
    local leaderH = ns.Column.Layout(inner)
    f.folded = f.foldListing
    if f.folded == nil then f.folded = not ns.ListingPanel.Warning() end
    f.filters:SetWidth(inner)
    local filterH = ns.Window.LayoutFilters()
    local accent = C.SearchAccent
    local y = categories(f.book, inner, top + 3, accent)
    y = target(f, inner, y, queueRow, accent)
    y = toolbar(f, inner, y)
    place(f.filters, f, PAD, y)
    f.filters:SetShown(f.book.expanded == true)
    if f.filters:IsShown() then y = y + filterH + GAP end
    f.column:SetShown(leaderH > 0)
    if leaderH > 0 then
        place(f.column, f, PAD, y, inner, leaderH)
        y = y + leaderH + GAP
    end
    local create = f.folded and f.listing.pill.kind == "NONE"
    f.fold:SetLabel((f.folded and "+ " or "– ") .. (create and L.CREATE_LISTING or L.MY_LISTING))
    f.fold.primary = create
    f.fold:SetOn(not f.folded)
    f.fold:Fit()
    local footH = math.max(26, f.fold:GetHeight(), 2 * S("smallSize") + 4)
    local footer = footH + 2 * PAD + (f.folded and 0 or listingH + GAP)
    local rowH = math.max(S("rowHeight"), ns.Rows.PlayerHeight(inner))
    local actual = math.max(height, y + 18 + rowH * 3 + footer)
    if f:GetHeight() ~= actual then
        f:SetHeight(actual)
        ns.Window.ApplyLook(f, width, actual)
    end
    local bottom = actual - footer
    place(f.rule, f, 0, bottom, width, 1)
    place(f.fold, f, width - PAD - f.fold:GetWidth(), bottom + PAD + math.floor((footH - f.fold:GetHeight()) / 2))
    place(f.summary, f, PAD, bottom + PAD, inner - f.fold:GetWidth() - GAP, footH)
    Book.Summary(f)
    f.listing:SetShown(not f.folded)
    if not f.folded then place(f.listing, f, PAD, bottom + PAD + footH + GAP, inner, listingH) end
    f.list:ClearAllPoints()
    f.list:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
    f.list:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, footer)
    f.list.viewHeight = bottom - y
end
