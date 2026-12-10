# `prodserver.mcp.deploy`
```MATLAB
endpoint = deploy(archive,host,port,opts)
```
Upload a Model Context Protocol-enabled CTF archive to an active MATLAB Production Server instance. Uses the MATLAB Production Server [RESTful API](https://www.mathworks.com/help/mps/restfuljson/restful-api-for-deployable-archive-upload.html). Before using this function, configure MATLAB Production Server to allow archive management via `--enable-archive-management` in the instance `main_config` file.

### Inputs 
| Argument | Type | Description | Example
| :---     | :--- | :---        | :---    |
| archive | string | Path to the `.ctf` file to upload. The archive's base name becomes the endpoint's archive segment, so it may contain only letters (A-Z, a-z), digits and `_`. It may not be `Framework`, which the framework's own request metric uses (`MCP_Framework_Request`). `deploy` raises `InvalidArchiveName` for a name that breaks these rules, before it contacts the server. | "/work/deploy/primeSequence.ctf" |
| host | string | Name of the network host running MATLAB Production Server, or a full server address such as `"https://mps.mathworks.com:9920"`. Optional; default `"localhost"`. With a full address, don't also give `port` or `scheme`. | "mps.mathworks.com" |
| port | double | Port number on host. Optional; default 9910. | 9910 |
### Outputs
| Argument | Type | Description | Example
| :---     | :--- | :---        | :---    |
| endpoint | string | Network endpoint of MCP server. | "http://localhost:9910/primeSequence/mcp" |

### Optional Inputs (Name/Value Pairs)
Pass optional arguments with *argument=value* syntax following required inputs. For example: `timeout=120`.
| Argument | Type | Description | Default | Example | 
| :---     | :--- | :---        | :---    |:---     |
| scheme | string | URL scheme. | "http" | "https" | 
| overwrite | logical | Overwrite existing archives. | true | true | 
| retry | integer | Number of attempts at each HTTP request, including the first. | 10 | 17 |
| timeout | integer | Number of seconds to wait for the health check and the `ping` requests that verify the upload. The framework check's discovery request waits at most 10 seconds. For the upload itself this is a connect timeout only, since a large archive can take longer to transfer. | 180 | 60 |
| verify | integer | Scales the verification budget: `deploy` sends up to `verify`×`retry` `ping` requests, `delay` seconds apart. Zero turns off verification. | 5 | 3 |
| delay | integer | Number of seconds to pause between retries. | 2 | 5 |

If `verify` is non-zero, `deploy` sends a `ping` to the uploaded archive to verify that upload and installation succeeded. A newly uploaded archive is typically recognized by MATLAB Production Server very quickly. Expect verification to take a few seconds.

Replacing an archive takes longer to show: for several seconds after the upload returns, the server goes on answering with the archive it replaces. So `deploy` waits until the archive answering `ping` is the one it uploaded. The archive identifies itself in the `MATLAB-MCP-Archive-UUID` header of its `ping` answer: the UUID the compiler gave it, which `deploy` reads from the `.ctf` file. When it has seen that build answer twice, with no answer from the old build in between, `deploy` returns. If the old build is still answering when verification runs out, `deploy` raises `prodserver:mcp:DeployedArchiveStale`. If no `pong` arrives at all, it raises `prodserver:mcp:DeployedArchiveUnresponsive`.

A 404, or an HTTP 500 whose reason phrase or body says "End of file", means the server is still loading the archive, so `deploy` pings again. So does a refused connection, as while the server restarts a worker. A `ping` that times out ends verification at once: it has already waited `timeout` seconds, and waiting that long on every attempt could take hours. If no `pong` arrives and verification ends on a refused connection or a timeout, the `DeployedArchiveUnresponsive` message says which. If `deploy` can't read the UUID from the `.ctf` file, any `pong` counts.

An archive built with an earlier version of the framework doesn't send the header. Then `deploy` asks the server's discovery API (`/api/discovery`, turned on with `--enable-discovery`) which build is installed, waiting at most 10 seconds for the answer. If discovery is off, any `pong` counts, as it always did.

### Upload Failures

`deploy` checks the server's answer to the upload before it starts verifying. If the server rejected the upload, `deploy` raises at once rather than pinging for an archive that will never appear. The error message includes the server's explanation when there is one.

`deploy` retries an upload that gets no answer or an HTTP 5xx status, up to `retry` attempts in all, `delay` seconds apart. It doesn't retry a 4xx status: the same request gets the same answer.

A 5xx is a server-side failure and may be transient. Check the server log, then call `deploy` again.

If the server fails to load the archive after the upload, the error message names the environment variable to set before restarting the server. See [Several Archives on One Server](#several-archives-on-one-server).

### Several Archives on One Server

Every MCP archive carries its own copy of the framework's classes. A MATLAB Production Server worker runs many archives, and in a worker, the first archive to use a class fixes that class's definition (its properties, defaults, constants and enumeration members) for every archive. Archives built with different copies of the framework have classes with the same names but different definitions, so in a worker that ran one of them first, the other can fail, crash the worker, or return wrong values.

This applies to archives built with:
- a release before 1.7.1;
- a framework whose classes have their plain names (`prodserver.mcp.io.MarshallURI`), such as a development checkout.

Releases from 1.7.1 on give their classes names that include the release (`prodserver.mcp.internal.r1_7_1.io.MarshallURI`), so their archives can share a worker with any other archive.

Two limits remain, whatever the release:
- **Only the framework's internal classes are renamed.** Other classes keep their plain names: the framework's public `prodserver.mcp.metrics` classes (`Scope`, `Type`, `Match`, `Catalog`), your own classes, and other toolboxes'. In a worker, the first archive to use such a class fixes its definition for every archive, so archives that carry different versions of it clash as described here. The metrics classes are for the desktop: don't call them from a deployed tool. For your own classes, deploy archives that carry only one version of each to one server, or give each version's archives their own worker pool.
- **A changed copy of a release isn't that release.** If you change a framework file in a renamed copy, such as a clone of the public repository or an installed toolbox, its archives still name the release (`1.7.1`). Neither `deploy` nor the worker guard can tell them from the release's own, so next to archives built with the unchanged release they can fail or return wrong values, with no warning. Don't change a release's framework files. If you must, keep the changed copy's archives in their own worker pool.

**The rule:** on one server, run MCP archives built with only one of those copies of the framework. To upgrade such a server, rebuild and redeploy every MCP archive, then restart the server's workers. Or keep each copy's archives in their own worker pool, with one `component-isolation` entry for each in the server's `main_config` (MATLAB Production Server R2024a and later). Each pool costs memory and worker start-up time, but no license seats. For example, with archives built with 1.6.0 and 1.5.0:

```
# Archives built with framework release 1.6.0
--component-isolation component-match=^(primeSequence|cleanSignal)$
# Archives built with framework release 1.5.0
--component-isolation component-match=^(earthquake)$
```

Don't put the release in an archive's name to make the match easier: the name is part of the archive's URL.

**`deploy` checks the rule** before it uploads anything, and warns when it's broken. When the archive is an MCP archive whose classes have plain names, `deploy` reads the server's archives from its discovery API (`/api/discovery`), in one request that runs none of them. Every MCP archive built with 1.7.1 or later names its framework identity there, in the help text of its MCP handler (`MCP-Framework-Identity:`). If another plain-named archive on the server was built with a different framework identity, `deploy` warns `prodserver:mcp:FrameworkVersionConflict`, naming the archives, and deploys. It warns rather than refuses because it can't see whether the server keeps archives apart, with multi-MCOS mode or `component-isolation`; if it doesn't, the worker guard refuses the second archive at run time, with the same identifier. To have `deploy` refuse instead, turn the warning into an error: `warning("error", "prodserver:mcp:FrameworkVersionConflict")`. To silence it, on a server that keeps archives apart: `warning("off", "prodserver:mcp:FrameworkVersionConflict")`.

An archive built before 1.7.1, or built with `discovery=false`, doesn't name its framework identity, so `deploy` counts it as different from any identity of 1.7.1 or later, and warns that it may be a release before 1.7.1. Two archives that both name none can't be told apart, so `deploy` lets them through. The archive being replaced doesn't count. If the server's discovery API doesn't answer, `deploy` warns (`prodserver:mcp:FrameworkCheckSkipped`) and deploys. Discovery is on by default from MATLAB Production Server R2027a; before that, start the server with `--enable-discovery`.

**What you see when the rule is broken** depends on which archive a worker ran first. Any request that reaches an archive counts, not only MCP requests: a `ping`, including `deploy`'s own verification ping and a load balancer's health check, loads the framework's classes from the archive pinged. So deploying a new archive can make it the first in the worker that answers its ping, and then the archives already there are the ones refused. Redeploying or removing any archive resets that, without restarting the worker: the worker loads the framework's classes again from the next archive to run, which needn't be the one redeployed. So after rebuilding archives, restart the workers; redeploying them isn't enough.

| The worker first ran | A later archive built with | What you see |
| :--- | :--- | :--- |
| An archive built with another plain-named copy of 1.7.1 or later, or a release before 1.7.1 | A plain-named copy of 1.7.1 or later | Every MCP and `signature` request to the later archive fails with HTTP 500 and JSON-RPC error `-32603`, whose `data.code` is `FrameworkVersionConflict` (in `prodserver.mcp.call`, a `prodserver:mcp:JsonRpcError`). The message names both framework identities. Its `ping` still answers, so `deploy`'s verification passes. The first archive keeps working. Restart the workers to clear it |
| An archive built with a release before 1.7.1, or with a plain-named copy | A release before 1.7.1 | Errors, worker crashes, or wrong results with no error. Those releases have no guard. A renamed archive (1.7.1 or later) running first doesn't affect them |

The error's `data` also names the two identities, for code to read: `data.loaded` is the identity of the framework the worker loaded first (`null` for a release before 1.7.1), and `data.archive` is this archive's. A release's identity is its number (`"1.7.1"`); a development build's is `dev-<hash>`. Read these rather than the message, whose wording may change.

A development build's message names it as `dev-<hash>`: 16 hexadecimal digits of a SHA-256 of the framework's files. Archives built from copies with the same files can share a worker, wherever each copy is, and whether or not it's a git clone. Any change to the framework, even one that wouldn't clash, makes another identity.

**Multi-MCOS mode** gives each archive its own copy of the classes, and the framework's guard steps aside in it. To turn it on, set the environment variable `MW_MULTIMCOS_MODE` to `true` on the server machine, then restart the server. Any value turns it on, `0` and `false` included: to turn it off, remove the variable.

Before 1.7.1, `deploy` and the definitions loader caught one form of the problem, and they still do. `deploy` can't always catch it. Verification uses `ping`, which doesn't load the tool definitions, so `deploy` can succeed and a later request fail. Depending on where it appears, the failure looks like this:

| Where | What you see |
| :--- | :--- |
| `deploy` | `prodserver:mcp:NeedMultiMCOSMode` |
| `prodserver.mcp.call` | `prodserver:mcp:JsonRpcError`, with code `-32603` |
| Any other MCP client, on `tools/list`, `tools/call`, `resources/list` or `resources/read` | HTTP 500 with JSON-RPC error `-32603` |

In the last two cases, the error message reports an internal error loading the archive's tool definitions, says to restart the server in multi-MCOS mode, and names `MW_MULTIMCOS_MODE`. If the tool definitions fail to load for any other reason, the message names the archive and the definition file and gives the reason instead. The server doesn't remember the failure; it tries to load the definitions again on the next request.

# Examples

Upload `primeSequence.ctf` to the MATLAB Production Server at a URL: here a shared server that uses HTTPS on port 9920.

```MATLAB
endpoint = prodserver.mcp.deploy("/work/deploy/primeSequence.ctf","https://mps.example.com:9920");
```
***

Upload `primeSequence.ctf` to a MATLAB Production Server instance running at `localhost:9910` using HTTPS, giving the host, port and scheme separately.

```MATLAB
endpoint = prodserver.mcp.deploy("/work/deploy/primeSequence.ctf","localhost",9910,scheme="https");
```
***

Upload `primeSequence.ctf` without verifying the upload.

```MATLAB
endpoint = prodserver.mcp.deploy("/work/deploy/primeSequence.ctf","localhost",9910,verify=0);
```
--- Copyright 2025-2026 The MathWorks, Inc. ---
