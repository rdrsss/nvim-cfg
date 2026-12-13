return function(T)
  for name in pairs(vim.fn.environ()) do
    if name:find("DB_UI_", 1, true) then
      vim.env[name] = nil
    end
  end
  local function press(key)
    assert(vim.fn.maparg(" " .. key, "n", false, true).desc, "missing " .. key)
    vim.api.nvim_feedkeys(" " .. key, "mx", false)
  end
  local root = T.cwd .. "/sample project"
  local project = require("config.project")
  T.file(root .. "/Makefile", { "run:", "\t@printf '%s\\n' \"$$NVIM_FIXTURE\"" })
  T.file(root .. "/.env", { "# example", "export NVIM_FIXTURE='hello world=1'", 'TOKEN="fixture-value"', "EMPTY=" })
  T.open(root .. "/src/app.txt", { "example" })
  T.test("project environment is explicit, literal and scoped to child processes", function()
    assert(not project.env(root))
    press("pe")
    T.eq("hello world=1", project.env(root).NVIM_FIXTURE)
    T.eq("", project.env(root).EMPTY)
    assert(not project.env(T.cwd))
    assert(not vim.env.NVIM_FIXTURE)
    press("br")
    assert(
      vim.wait(5000, function()
        local first = vim.fn.getqflist()[1]
        return first and first.text == "hello world=1"
      end),
      "missing environment in project command"
    )
    press("pe")
    assert(not project.env(root))
  end)
  T.test("invalid dotenv input is rejected without leaking values or running scripts", function()
    T.file(root .. "/.env", { "SECRET=private-value", "touch private-value" })
    press("pe")
    assert(not project.env(root))
    assert(not vim.uv.fs_stat(root .. "/private-value"))
    assert(not vim.fn.execute("messages"):find("private-value", 1, true))
  end)
  T.test("project terminal runs at the root and preserves its shell across toggles", function()
    vim.o.shell = "/bin/sh"
    T.file(root .. "/.env", { "NVIM_FIXTURE=terminal-ok" })
    press("pe")
    press("pt")
    local buf = vim.api.nvim_get_current_buf()
    local job = vim.b.terminal_job_id
    T.eq("terminal", vim.bo.buftype)
    T.eq(root, project.root())
    vim.api.nvim_chan_send(job, 'printf "%s" "$NVIM_FIXTURE" > result.txt\n')
    assert(
      vim.wait(3000, function()
        return vim.fn.filereadable(root .. "/result.txt") == 1
          and vim.fn.readfile(root .. "/result.txt")[1] == "terminal-ok"
      end),
      "terminal environment or cwd"
    )
    vim.cmd.stopinsert()
    press("pt")
    T.eq(-1, vim.fn.bufwinid(buf))
    press("pt")
    T.eq(job, vim.b.terminal_job_id)
    vim.cmd.stopinsert()
    press("pt")
    vim.fn.jobstop(job)
    press("pe")
    T.eq(T.cwd, vim.fn.getcwd())
  end)

  T.test("HTTP parser rejects unresolved variables, unsupported URLs and invalid headers", function()
    local http = require("config.http")
    T.open(root .. "/example.rest", { "GET {{BASE}}/status" })
    T.eq("http", vim.bo.filetype)
    assert(not http.request({ "GET {{BASE}}/status" }, 1, {}))
    assert(not http.request({ "POST file:///tmp/missing" }, 1, {}))
    assert(not http.request({ "GET http://localhost", "invalid header" }, 1, {}))
    local data =
      assert(http.request({ "###", "POST {{BASE}}/status", "", "one", "two" }, 1, { BASE = "https://localhost" }))
    assert(data:find('url = "https://localhost/status"', 1, true))
    assert(data:find('data-raw = "one\\ntwo"', 1, true))
  end)

  T.test("HTTP client sends only the current request and displays headers and body", function()
    T.need("curl")
    T.file(root .. "/.env", { "TOKEN=fixture-value" })
    T.open(root .. "/requests.http", { "" })
    press("pe")
    local server = vim.system({
      "python3",
      "-c",
      [[
from http.server import BaseHTTPRequestHandler, HTTPServer
class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        data = self.rfile.read(int(self.headers['Content-Length']))
        self.send_response(201)
        self.end_headers()
        self.wfile.write(self.headers['X-Test'].encode() + b' ' + data)
s = HTTPServer(('127.0.0.1', 0), Handler)
with open('port', 'w') as f: f.write(str(s.server_port))
s.timeout = 8
s.handle_request()
]],
    }, { cwd = root })
    assert(vim.wait(3000, function()
      return vim.fn.filereadable(root .. "/port") == 1
    end))
    local port = vim.fn.readfile(root .. "/port")[1]
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {
      "GET http://127.0.0.1:1/unused",
      "### create",
      "POST http://127.0.0.1:" .. port .. "/echo",
      "X-Test: {{TOKEN}}",
      "Content-Type: application/json",
      "",
      '{"name":"test"}',
      "###",
      "GET http://127.0.0.1:1/unused",
    })
    vim.api.nvim_win_set_cursor(0, { 4, 0 })
    local system, argv = vim.system
    vim.system = function(args, ...)
      if args[1] == "curl" then
        argv = args
      end
      return system(args, ...)
    end
    press("ar")
    vim.system = system
    assert(argv and not table.concat(argv, " "):find("fixture-value", 1, true), "variable visible in argv")
    assert(
      vim.wait(5000, function()
        return vim.bo.filetype == "httpresponse"
      end),
      "no response"
    )
    local response = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
    assert(response:find("201 Created", 1, true) and response:find('fixture-value {"name":"test"}', 1, true), response)
    T.eq(false, vim.bo.swapfile)
    T.eq(0, server:wait(3000).code)
    press("ac")
    T.eq("http", vim.bo.filetype)
    press("pe")
  end)

  T.test("opening and saving SQL does not execute it, explicit buffer execution does", function()
    T.open("manual.sql", { "create table sample(value text);" })
    vim.b.db = "sqlite:" .. T.cwd .. "/manual.db"
    vim.b.disable_autoformat = true
    vim.cmd("silent write")
    assert(not vim.uv.fs_stat("manual.db"), "SQL ran on save")
    local finished = false
    vim.api.nvim_create_autocmd("User", {
      pattern = "*/DBExecutePost",
      once = true,
      callback = function()
        finished = true
      end,
    })
    press("sq")
    assert(
      vim.wait(5000, function()
        return finished and vim.fn.getfsize("manual.db") > 0
      end),
      "no database created"
    )
    T.eq("sample", vim.trim(vim.system({ "sqlite3", "manual.db", ".tables" }):wait().stdout))
    vim.cmd("only!")
  end)
  T.test("database browser lists a disposable SQLite connection", function()
    T.need("sqlite3")
    local db = T.cwd .. "/fixture.db"
    T.eq(0, vim.system({ "sqlite3", db, "CREATE TABLE items(id INTEGER); INSERT INTO items VALUES(42);" }):wait().code)
    vim.g.dbs = { Fixture = "sqlite:" .. db }
    press("sb")
    T.eq(0, vim.g.db_ui_execute_on_save)
    assert(
      vim.wait(3000, function()
        for _, win in ipairs(vim.api.nvim_list_wins()) do
          local buf = vim.api.nvim_win_get_buf(win)
          if
            vim.bo[buf].filetype == "dbui"
            and table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false)):find("Fixture")
          then
            return true
          end
        end
      end),
      "missing database drawer"
    )
    vim.cmd("DBUIClose")
  end)
  T.test("SQL selection executes against the buffer connection without running other lines", function()
    T.open("query.sql", { "select id from items;", "delete from items;" })
    vim.b.db = "sqlite:" .. T.cwd .. "/fixture.db"
    assert(vim.fn.maparg(" sq", "x", false, true).desc)
    vim.api.nvim_feedkeys("ggV sq", "mx", false)
    assert(
      vim.wait(5000, function()
        for _, win in ipairs(vim.api.nvim_list_wins()) do
          local buf = vim.api.nvim_win_get_buf(win)
          if
            vim.bo[buf].filetype == "dbout" and table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false)):find("42")
          then
            return true
          end
        end
      end),
      "missing SQL result"
    )
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      local opts = vim.bo[vim.api.nvim_win_get_buf(win)]
      if opts.filetype == "dbout" then
        assert(not opts.swapfile and not opts.undofile and not opts.modeline, "query result persistence")
      end
    end
    T.eq("42", vim.trim(vim.system({ "sqlite3", "fixture.db", "select id from items;" }):wait().stdout))
    vim.cmd("only!")
  end)

  T.test("Go coverage shows covered and missed lines and toggles signs", function()
    T.file("go.mod", { "module example.org/cover", "go 1.21" })
    T.file("sample_test.go", { "package cover", 'import "testing"', "func TestOne(t *testing.T) { One() }" })
    T.open("sample.go", { "package cover", "func One() int { return 1 }", "func Two() int { return 2 }" })
    local result = vim.system({ "go", "test", "-coverprofile=coverage.out" }):wait(60000)
    assert(result.code == 0, result.stderr)
    local function signs()
      return vim.fn.sign_getplaced(vim.api.nvim_get_current_buf(), { group = "coverage" })[1].signs
    end
    press("vl")
    assert(
      vim.wait(3000, function()
        return #signs() == 2
      end),
      vim.inspect(signs())
    )
    T.eq("coverage_covered", signs()[1].name)
    T.eq("coverage_uncovered", signs()[2].name)
    press("vt")
    T.eq(0, #signs())
    press("vt")
    T.eq(2, #signs())
    press("vs")
    T.eq("coverage", vim.bo.filetype)
    assert(table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false)):find("sample.go", 1, true))
    require("coverage.summary").close()
    press("vc")
    T.eq(0, #signs())
  end)
end
