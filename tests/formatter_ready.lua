-- Client initialization can finish before indexing. Retry only a timed-out
-- readiness probe. The real save still runs once with the editor's timeout.
return function(client, params, buf)
  local reply, err = client:request_sync("textDocument/formatting", params, 8000, buf)
  if not reply and err == "timeout" then
    reply, err = client:request_sync("textDocument/formatting", params, 20000, buf)
  end
  assert(reply and not reply.err, vim.inspect(err or reply))
end
