function disconnectAll(clients)
%disconnectAll Disconnect every client in a revision-to-client dictionary.

% Copyright 2026 The MathWorks, Inc.

    for k = keys(clients)'
        try
            c = clients{k};
            c.disconnect();
        catch
        end
    end
end
