function text = toHex(bytes)
%toHex Bytes as lower-case hexadecimal text, two digits per byte.
%
%   TEXT = prodserver.mcp.crypto.toHex(BYTES) is the form a digest takes:
%   a SHA-256 is 64 characters.
%
%   See also prodserver.mcp.crypto.sha256

% Copyright 2026 The MathWorks, Inc.

    arguments
        bytes (1,:) uint8
    end

    text = string(lower(reshape(dec2hex(bytes, 2).', 1, [])));
end
