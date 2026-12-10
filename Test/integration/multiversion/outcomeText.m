function text = outcomeText(x)
%outcomeText The normalized text C5 compares: a response body or an error.
%   TEXT = outcomeText(RESPONSE) is the JSON of a matlab.net.http response
%   body without its "id". TEXT = outcomeText(ERR) is "ERROR <identifier>:
%   <message>" for an MException. Only values that differ between two
%   correct runs are masked: UUIDs, and the opaque session token of the
%   2025-06-18 revision (a "v1." form). Everything else is compared as it
%   is, so two different identifiers or payloads stay different.

% Copyright 2026 The MathWorks, Inc.

    if isa(x, "MException")
        text = "ERROR " + string(x.identifier) + ": " + mask(string(x.message));
        return
    end
    data = x.Body.Data;
    if isstruct(data) && isfield(data, "id")
        data = rmfield(data, "id");
    end
    text = mask(string(jsonencode(data)));
end

function s = mask(s)
    s = regexprep(s, "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}", "<uuid>");
    s = regexprep(s, "v1\.[A-Za-z0-9_\-]{16,}(\.[A-Za-z0-9_\-]+)*", "<session>");
end
