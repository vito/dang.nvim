local source = debug.getinfo(1, 'S').source:sub(2)
vim.opt.runtimepath:prepend(vim.fn.fnamemodify(source, ':p:h:h'))

assert(pcall(vim.treesitter.language.inspect, 'dang'), 'dang parser not found; install it first')

-- The last capture on a character is the one Neovim shows.
local function winning_capture(buf, row, col)
  local captures = vim.treesitter.get_captures_at_pos(buf, row, col)
  return captures[#captures] and captures[#captures].capture or 'none'
end

-- Each expected { text, capture } is searched for after the previous one, and
-- every character of it must have that capture.
local function assert_highlights(case)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { case.source })
  local parser = vim.treesitter.get_parser(buf, 'dang')
  vim.treesitter.start(buf, 'dang')
  assert(not parser:parse()[1]:root():has_error(), 'does not parse: ' .. case.source)

  local pos = 1
  for _, expected in ipairs(case) do
    local text, capture = expected[1], expected[2]
    local first, last = case.source:find(text, pos, true)
    assert(first, string.format('%s: %q not found', case.source, text))
    for col = first, last do
      local got = winning_capture(buf, 0, col - 1)
      assert(
        got == capture,
        string.format('%s: expected @%s on %q, got @%s', case.source, capture, text, got)
      )
    end
    pos = last + 1
  end
  vim.api.nvim_buf_delete(buf, { force = true })
end

local cases = {
  -- Extending a type.
  {
    source = 'extend type User { greeting: String! { name } }',
    { 'extend', 'keyword' },
    { 'type', 'keyword' },
    { 'User', 'type' },
    { 'greeting', 'function.method' },
    { 'String', 'type' },
    { '!', 'operator' },
  },
  {
    source = 'extend type Outer.Middle.Inner { n: Int! { 1 } }',
    { 'extend', 'keyword' },
    { 'type', 'keyword' },
    { 'Outer', 'type' },
    { '.', 'punctuation.delimiter' },
    { 'Middle', 'type' },
    { '.', 'punctuation.delimiter' },
    { 'Inner', 'type' },
  },
  {
    source = 'extend type Bag[a: Numeric!] { sum: a { items.sum } }',
    { 'extend', 'keyword' },
    { 'Bag', 'type' },
    { '[', 'punctuation.bracket' },
    { 'a', 'type' },
    { ':', 'punctuation.delimiter' },
    { 'Numeric', 'type' },
    { '!', 'operator' },
    { ']', 'punctuation.bracket' },
    { 'sum', 'function.method' },
    { 'a', 'type' },
  },
  {
    source = 'extend type Bag[String!, [Int!]!, Lib.Pet] { n: Int! { 1 } }',
    { 'Bag', 'type' },
    { 'String', 'type' },
    { '!', 'operator' },
    { 'Int', 'type' },
    { 'Lib', 'type' },
    { '.', 'punctuation.delimiter' },
    { 'Pet', 'type' },
  },
  {
    source = 'extend type Bag[+a, -b!, =c: Ordered, d!] { n: Int! { 1 } }',
    { '+', 'operator' },
    { 'a', 'type' },
    { '-', 'operator' },
    { 'b', 'type' },
    { '!', 'operator' },
    { '=', 'operator' },
    { 'c', 'type' },
    { 'Ordered', 'type' },
    { 'd', 'type' },
    { '!', 'operator' },
  },

  -- `extend` anywhere else is a name.
  { source = 'let extend = 1', { 'let', 'keyword' }, { 'extend', 'function.method' } },
  { source = 'extend', { 'extend', 'variable' } },
  {
    source = 'extend(extend: extend)',
    { 'extend', 'function.call' },
    { 'extend', 'property' },
    { 'extend', 'variable' },
  },
  { source = 'extend { 1 }', { 'extend', 'function.call' } },
  { source = 'plan.extend', { 'plan', 'variable' }, { 'extend', 'function.method.call' } },
  { source = 'plan.extend(1)', { 'extend', 'function.method.call' } },
  { source = 'plan.{{ extend }}', { 'extend', 'property' } },
  {
    source = 'type Plan { extend(extend: Int!): Int! { extend } }',
    { 'type', 'keyword' },
    { 'extend', 'function.method' },
    { 'extend', 'variable.parameter' },
    { 'extend', 'variable' },
  },

  -- Type parameters and variables.
  {
    source = 'type Box[+a!, -b, =c, d: Ordered!] { value: a }',
    { 'Box', 'type' },
    { '+', 'operator' },
    { 'a', 'type' },
    { '!', 'operator' },
    { '-', 'operator' },
    { 'b', 'type' },
    { '=', 'operator' },
    { 'c', 'type' },
    { 'd', 'type' },
    { 'Ordered', 'type' },
    { '!', 'operator' },
    { 'value', 'function.method' },
    { 'a', 'type' },
  },
  {
    source = 'first[a!](xs: [a!]!): a? { null }',
    { 'first', 'function.method' },
    { 'a', 'type' },
    { '!', 'operator' },
    { 'xs', 'variable.parameter' },
    { 'a', 'type' },
    { '!', 'operator' },
    { ']', 'punctuation.bracket' },
    { '!', 'operator' },
    { 'a?', 'type' },
    { 'null', 'constant.builtin' },
  },

  -- Block fields.
  {
    source = 'type Cmd[m] { &transform(x: m): m = { x => x } }',
    { '&', 'operator' },
    { 'transform', 'function.method' },
    { 'x', 'variable.parameter' },
    { 'm', 'type' },
    { 'm', 'type' },
    { '=', 'operator' },
    { 'x', 'variable.parameter' },
    { '=>', 'operator' },
    { 'x', 'variable' },
  },

  -- Fragments.
  {
    source = 'fragment Bits on User depth 3 {{ name, ...Rest, ... on Admin {{ level }} }}',
    { 'fragment', 'keyword' },
    { 'Bits', 'type' },
    { 'on', 'keyword' },
    { 'User', 'type' },
    { 'depth', 'keyword' },
    { '3', 'number' },
    { 'name', 'property' },
    { '...', 'punctuation.special' },
    { 'Rest', 'type' },
    { '...', 'punctuation.special' },
    { 'on', 'keyword' },
    { 'Admin', 'type' },
    { 'level', 'property' },
  },

  -- Effects.
  {
    source = 'work(): Int! emits Tick! | Log! { emit Tick(1) }',
    { 'emits', 'keyword' },
    { 'Tick', 'type' },
    { '|', 'punctuation.special' },
    { 'Log', 'type' },
    { 'emit', 'keyword' },
    { 'Tick', 'function.call' },
  },
  {
    source = 'work handle { l: Log! => collect(l) }',
    { 'work', 'variable' },
    { 'handle', 'keyword' },
    { 'l', 'variable' },
    { '=>', 'operator' },
    { 'collect', 'function.call' },
  },
}

for _, case in ipairs(cases) do
  assert_highlights(case)
end

print(string.format('ok - %d highlight cases', #cases))
