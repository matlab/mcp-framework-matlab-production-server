function plan = callSetPlan(tools)
%callSetPlan The cross-release call set, as a list of steps.
%   PLAN = callSetPlan(TOOLS) returns a struct array with fields revision,
%   label, method and params: the requests test-spec section 6 lists, under
%   each protocol revision, for an archive holding TOOLS. Run a step with
%   runCallStep; tCrossRelease interleaves two archives' plans step by step.
%
%   Each revision starts with a "connect" step and a recorded handshake:
%   initialize under 2025-06-18, server/discover under 2026-07-28, so a
%   wrong constant in serverInfo shows up in C5.

% Copyright 2026 The MathWorks, Inc.

    arguments
        tools (1,:) string
    end
    plan = struct("revision", {}, "label", {}, "method", {}, "params", {});
    for revision = ["2025-06-18", "2026-07-28"]
        add("connect", "", struct());
        if revision == "2025-06-18"
            add("initialize", "initialize", struct("protocolVersion", revision, ...
                "capabilities", struct(), "clientInfo", struct("name", "xv", "version", "1.0.0")));
        else
            add("server/discover", "server/discover", struct());
        end
        add("tools/list", "tools/list", struct());
        add("resources/list", "resources/list", struct());
        add("resources/read listed", "resources/read", struct("uri", "<first listed>"));
        add("resources/read unknown", "resources/read", ...
            struct("uri", "mcpdata://default.zzzzz/00000000000000000000000000/none"));
        add("ping", "ping", struct());
        call("xvAdd ok", "xvAdd", struct("a", 2, "b", 3));
        call("xvAdd missing argument", "xvAdd", struct("a", 2));
        call("xvAdd unknown argument", "xvAdd", struct("a", 2, "b", 3, "c", 4));
        call("xvAdd wrong type", "xvAdd", struct("a", "two", "b", 3));
        call("unknown tool", "noSuchTool", struct());
        if ismember("xvFail", tools)
            call("xvFail raises", "xvFail", struct());
        end
        if ismember("xvTable", tools)
            call("xvTable", "xvTable", struct());
        end
        if ismember("xvSum", tools)
            call("xvSum by value", "xvSum", struct("x", [1 2 3]));
            call("xvSum by URL, file", "xvSum", struct("xURL", "<file>"));
            call("xvSum by URI, file", "xvSum", struct("xURI", "<file>"));
            call("xvSum by URL, json", "xvSum", struct("xURL", "json:x?[1,2,3]"));
            call("xvSum by URL, literal", "xvSum", struct("xURL", "literal:x"));
            call("xvSum by URL, workspace", "xvSum", struct("xURL", "workspace:x"));
        end
        if ismember("xvHand", tools)
            % S4a: a hand-written wrapper, which names framework classes.
            call("xvHand by URL, file", "xvHand", struct("xURL", "<file>"));
        end
        if ismember("xvcShape", tools)
            call("xvcShape", "xvcShape", struct());
        end
        add("unknown method", "no/such/method", struct());
        add("no method", "<none>", struct());
    end

    function call(label, tool, args)
        add(label, "tools/call", struct("name", tool, "arguments", args));
    end

    function add(label, method, params)
        plan(end + 1) = struct("revision", revision, "label", revision + " " + label, ...
            "method", method, "params", params);
    end
end
