-- What the commands of venule-html do. Each function in `html` belongs to an entry in plugin.toml.
local html = {}

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
local function add(list, x) list[#list + 1] = x end

-- Emmet ------------------------------------------------------------------------
-- An abbreviation such as `ul>li.item$*3>a` becomes a tree of nodes, and the tree becomes lines.

local empty = {}
for w in ("area base br col embed hr img input link meta source track wbr"):gmatch("%a+") do empty[w] = true end
local inline = {}
for w in ("a abbr b bdi bdo button cite code del dfn em i ins kbd label mark q s samp small span strong sub sup time u var"):gmatch("%a+") do inline[w] = true end
-- The child that an element without a name is.
local child = { ul = "li", ol = "li", menu = "li", table = "tr", tbody = "tr", thead = "tr", tfoot = "tr", tr = "td", select = "option", optgroup = "option", datalist = "option", dl = "dt", p = "span" }
local short = {
  btn = "button", bq = "blockquote", fig = "figure", figc = "figcaption", sect = "section", art = "article", hdr = "header",
  ftr = "footer", adr = "address", dlg = "dialog", str = "strong", opt = "option", tarea = "textarea", leg = "legend", fset = "fieldset",
  tem = "template", ifr = "iframe", cap = "caption",
}
-- Attributes that an element has from the start.
local given = {
  a = { { "href", "" } }, img = { { "src", "" }, { "alt", "" } }, link = { { "rel", "stylesheet" }, { "href", "" } }, form = { { "action", "" } },
  label = { { "for", "" } }, input = { { "type", "text" }, { "name", "" }, { "id", "" } }, button = { { "type", "button" } },
  iframe = { { "src", "" }, { "title", "" } }, option = { { "value", "" } }, select = { { "name", "" }, { "id", "" } },
  textarea = { { "name", "" }, { "id", "" } }, meta = { { "name", "" }, { "content", "" } }, abbr = { { "title", "" } }, video = { { "src", "" } }, audio = { { "src", "" } },
}

local page = [[<!doctype html>
<html lang="en">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1">
	<title></title>
</head>
<body>
	
</body>
</html>]]

-- What is between the bracket at `at` and its partner, and where it goes on.
local function between(s, at, open, close)
  local deep, i, quote = 0, at, nil
  while i <= #s do
    local c = s:sub(i, i)
    if quote then if c == quote then quote = nil end
    elseif (c == '"' or c == "'") and open == "[" then quote = c
    elseif c == open then deep = deep + 1
    elseif c == close then
      deep = deep - 1
      if deep == 0 then return s:sub(at + 1, i - 1), i + 1 end
    end
    i = i + 1
  end
  error("“" .. open .. "” is never closed", 0)
end

local function set(node, name, value)
  for _, a in ipairs(node.attrs) do
    if a[1] == name then a[2] = name == "class" and a[2] .. " " .. value or value return end
  end
  add(node.attrs, { name, value })
end

local function read_attributes(node, s)
  local i = 1
  while true do
    i = s:find("%S", i)
    if not i then return end
    local name, after = s:match("^([^%s=]+)()", i)
    if not name then error("“[" .. s .. "]” has no name before a =", 0) end
    local value = ""
    if s:sub(after, after) == "=" then
      local quote = s:sub(after + 1, after + 1)
      if quote == '"' or quote == "'" then
        local stop = s:find(quote, after + 2, true) or #s + 1
        value, after = s:sub(after + 2, stop - 1), stop + 1
      else
        value, after = s:match("^(%S*)()", after + 1)
      end
    end
    set(node, name, value)
    i = after
  end
end

local function read(s)
  local at = 1
  local group

  local function element()
    local node = { attrs = {}, kids = {}, times = nil }
    if s:sub(at, at) == "(" then
      at = at + 1
      node.group = true
      node.kids = group(true)
    else
      local from = at
      local name = s:match("^[%a][%w%-:]*", at) or s:match("^!+", at)
      if name then node.name, at = name, at + #name end
      while true do
        local c = s:sub(at, at)
        if c == "." or c == "#" then
          local word = s:match("^[%w_%-%$@:/%%]+", at + 1)
          if not word then error("There is no name after “" .. c .. "”", 0) end
          at = at + 1 + #word
          set(node, c == "." and "class" or "id", word)
        elseif c == "[" then
          local inside
          inside, at = between(s, at, "[", "]")
          read_attributes(node, inside)
        elseif c == "{" then
          node.text, at = between(s, at, "{", "}")
        else break end
      end
      if at == from then error("“" .. s:sub(at) .. "” is no abbreviation", 0) end
    end
    local n = s:match("^%*(%d+)", at)
    if n then
      node.times, at = tonumber(n), at + 1 + #n
      if node.times > 500 then error("That is more than 500 at once", 0) end
    end
    return node
  end

  -- A row of elements with what is inside of them, up to the end or a `)`.
  function group(inner)
    local top = { kids = {} }
    local path = { top }
    while true do
      local node = element()
      add(path[#path].kids, node)
      local c = s:sub(at, at)
      if c == "" then
        if inner then error("“(” is never closed", 0) end
        return top.kids
      end
      at = at + 1
      if c == ")" and inner then return top.kids
      elseif c == ">" then add(path, node)
      elseif c == "^" then
        if #path > 1 then path[#path] = nil end
        while s:sub(at, at) == "^" do
          if #path > 1 then path[#path] = nil end
          at = at + 1
        end
      elseif c ~= "+" then error("“" .. s:sub(at - 1) .. "” does not belong there", 0) end
    end
  end

  return group(false)
end

-- `$` as the number of the repetition, `$$` with zeros in front, `$@-` backwards, `$@3` from 3 on.
local function numbered(text, n, of)
  return (text:gsub("(%$+)(@?)(%-?)(%d*)", function(signs, mark, back, from)
    local first = mark ~= "" and tonumber(from) or 1
    local x = mark ~= "" and back ~= "" and first + of - n or first + n - 1
    return string.format("%0" .. #signs .. "d", x) .. (mark == "" and back .. from or "")
  end))
end

local lorem = "lorem ipsum dolor sit amet consectetur adipiscing elit sed do eiusmod tempor incididunt ut labore et dolore magna aliqua"

local function some_text(n)
  local all, out = {}, {}
  for w in lorem:gmatch("%a+") do add(all, w) end
  for i = 1, n do add(out, all[(i - 1) % #all + 1]) end
  local s = table.concat(out, " ")
  return s:sub(1, 1):upper() .. s:sub(2) .. "."
end

local write

-- The lines of one element. `n` of `of` is the repetition it is in.
local function write_one(node, parent, n, of, out, ind, step)
  if node.group then return write(node.kids, parent, n, of, out, ind, step) end
  local name = node.name
  local words = name and name:match("^lorem(%d*)$")
  if words then return add(out, ind .. some_text(math.min(tonumber(words) or 30, 1000))) end
  if not name and #node.attrs == 0 and node.text then return add(out, ind .. numbered(node.text, n, of)) end
  local kind
  if name then
    -- `input:email` and `link:css`.
    local base, rest = name:match("^(input):(.+)$")
    if base then name, kind = base, rest end
    name = short[name] or name
  else
    name = child[parent] or (inline[parent] and "span") or "div"
  end
  local attrs = {}
  local has = {}
  for _, a in ipairs(node.attrs) do has[a[1]] = a[2] end
  for _, a in ipairs(given[name] or {}) do
    if not has[a[1]] then add(attrs, { a[1], a[1] == "type" and kind or a[2] }) end
    if has[a[1]] then add(attrs, { a[1], has[a[1]] }) has[a[1]] = false end
  end
  for _, a in ipairs(node.attrs) do if has[a[1]] then add(attrs, a) end end
  local open = "<" .. name
  for _, a in ipairs(attrs) do open = open .. " " .. a[1] .. '="' .. numbered(a[2], n, of) .. '"' end
  open = open .. ">"
  if empty[name] then return add(out, ind .. open) end
  local text = node.text and numbered(node.text, n, of) or ""
  if #node.kids == 0 then return add(out, ind .. open .. text .. "</" .. name .. ">") end
  local inside = {}
  if text ~= "" then add(inside, text) end
  write(node.kids, name, n, of, inside, "", step)
  -- Something short and inline stays on the line.
  local kid = node.kids[1]
  if #inside == 1 and #node.kids == 1 and (inline[kid.name or ""] or (kid.text and not kid.name) or (not kid.name and inline[child[name] or name])) then
    return add(out, ind .. open .. inside[1] .. "</" .. name .. ">")
  end
  add(out, ind .. open)
  for _, line in ipairs(inside) do add(out, ind .. step .. line) end
  add(out, ind .. "</" .. name .. ">")
end

function write(nodes, parent, n, of, out, ind, step)
  for _, node in ipairs(nodes) do
    for i = 1, node.times or 1 do
      write_one(node, parent, node.times and i or n, node.times or of, out, ind, step)
      if #out > 5000 then error("That makes more than 5000 lines", 0) end
    end
  end
end

-- How this file indents: the first indented line says it.
local function step_of(file)
  for r = 1, math.min(file:rows(), 500) do
    local ind = file:line(r):match("^(%s+)%S")
    if ind then return ind:sub(1, 1) == "\t" and "\t" or #ind >= 4 and #ind % 4 == 0 and "    " or "  " end
  end
  return "  "
end

-- Where the abbreviation at the cursor starts and ends in `line`: what is between spaces and tags,
-- or else the last one before the cursor.
local function abbreviation(line, col)
  local from, stop = 1, 0
  local i = 1
  while i <= #line do
    local c = line:sub(i, i)
    if c:match("%s") then i = i + 1
    elseif c == "<" then i = (line:find(">", i, true) or #line) + 1
    else
      if i > col and stop > 0 then break end
      local start, deep = i, 0
      while i <= #line do
        c = line:sub(i, i)
        if c == "[" or c == "{" then deep = deep + 1
        elseif c == "]" or c == "}" then deep = deep - 1
        elseif deep <= 0 and (c:match("%s") or c == "<") then break end
        i = i + 1
      end
      from, stop = start, i - 1
      if stop >= col then break end
    end
  end
  return from, stop
end

function html.expand(file)
  local cur = file:cursor()
  local line = file:line(cur.row)
  local from, stop = abbreviation(line, math.min(cur.col, #line))
  local selected = file:selection()
  if selected and selected.row == selected.end_row then from, stop = selected.col, selected.end_col - 1 end
  local text = line:sub(from, stop)
  if trim(text) == "" then return ven.say("Write an abbreviation first, such as ul>li*3") end
  local step, ind = step_of(file), line:match("^%s*")
  local out = {}
  if text == "!" then
    for l in (page .. "\n"):gmatch("(.-)\n") do add(out, (l:gsub("\t", step))) end
  else
    local good, wrong = pcall(function() write(read(text), "", 1, 1, out, "", step) end)
    if not good then return ven.say(tostring(wrong), "bad") end
  end
  -- The cursor goes to the first place that is still empty.
  local row, col
  for i, l in ipairs(out) do
    local at = l:match('=""()') or l:match("></()") or (l:match("^%s+$") and #l + 1)
    if at and not row then row, col = i, at - (l:match('=""()') == at and 1 or l:match("></()") == at and 2 or 0) end
  end
  for i = 2, #out do out[i] = ind .. out[i] end
  file:edit({ row = cur.row, col = from, end_row = cur.row, end_col = stop + 1, text = table.concat(out, "\n") })
  if row then ven.open(file.path, cur.row + row - 1, col + (row == 1 and from - 1 or #ind)) end
end

-- Classes ----------------------------------------------------------------------

-- The word under the cursor, with hyphens.
local function word_here(line, col)
  for at, word, stop in line:gmatch("()([%w_%-:/%.]+)()") do if col >= at and col < stop then return word end end
end

function html.rule(file)
  local cur = file:cursor()
  local name = word_here(file:line(cur.row), cur.col)
  if not name then return ven.say("Put the cursor on a class or an id") end
  local places = {}
  -- `:` and `/` in a class have a backslash in CSS.
  local wanted = name:gsub("[:/%.]", "\\%0")
  local function look(path, text)
    local row = 0
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
      row = row + 1
      local from = 1
      while #places < 200 do
        local a, z = line:find(wanted, from, true)
        if not a then break end
        from = z + 1
        local before = line:sub(a - 1, a - 1)
        if (before == "." or before == "#") and not line:sub(z + 1, z + 1):match("[%w_%-\\]") and not line:match("^%s*[%w%-]+%s*:%s") then
          add(places, { path = path, row = row, col = a - 1, text = trim(line):sub(1, 120) })
          break
        end
      end
    end
  end
  look(file.path, file:text())
  for _, kind in ipairs({ "css", "scss", "less", "pcss" }) do
    for _, path in ipairs(ven.find("**/*." .. kind)) do
      if not path:match("%.min%.css$") then look(path, ven.read(path) or "") end
    end
  end
  if #places == 0 then return ven.say("There is no rule for " .. name) end
  if #places == 1 then return ven.open(places[1].path, places[1].row, places[1].col) end
  local items = {}
  for _, p in ipairs(places) do add(items, { title = p.path .. ":" .. p.row, note = p.text }) end
  ven.pick("Rules for " .. name, items, function(item)
    for i, x in ipairs(items) do if x.title == item.title then return ven.open(places[i].path, places[i].row, places[i].col) end end
  end)
end

-- Browser ----------------------------------------------------------------------

function html.browse(file)
  if not ven.exists(file.path) then return ven.say("Save this file first", "bad") end
  ven.run({ "open", file.path }, function(mac)
    if mac.code == 0 then return end
    ven.run({ "xdg-open", file.path }, function(linux)
      if linux.code ~= 0 then ven.say("Could not open a browser", "bad") end
    end)
  end)
end

return html
