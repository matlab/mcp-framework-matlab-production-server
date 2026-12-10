function definition = mcpDefinition(tool,fcn,opts)
%mcpDefinition Generate a definition for tool from the code in fcn.

% Copyright 2025-2026 The MathWorks, Inc.

    arguments(Input)
        tool (1,1) string  % Name of the tool on the MCP server.
        fcn (1,1) string   % Function the tool calls. Must be on the MATLAB path.
        opts.encoding (1,1) prodserver.mcp.internal.r1_7_1.WireEncoding = "JSON";
        opts.typemap struct {mustBeScalarOrEmpty} = []
        opts.defs struct {mustBeScalarOrEmpty} = []
        opts.stage (1,1) prodserver.mcp.internal.r1_7_1.BuildStage = "Definition"
    end

    import prodserver.mcp.internal.r1_7_1.MCPConstants
    import prodserver.mcp.internal.hasField
    import prodserver.mcp.internal.parameterDescription    

    if exist(fcn,"file") == false
        error("prodserver:mcp:ToolFcnNotFound", "MCP function %s " + ...
            "not found.", fcn);
    end

    mf = prodserver.mcp.internal.metafunction(fcn);

    if isempty(mf)
        error("prodserver:mcp:CannotParseToolFcn", "Cannot parse MCP " + ...
            "function file %s. Verify that the file contains at least one " + ...
            "MATLAB function.", fcn);
    end

    %
    % MCP Tool Description
    % 

    definition.tools.name = tool;

    % Tool description from function comments (shared with SchemaObserver).
    desc = prodserver.mcp.internal.toolDescription(mf);
    if desc == string(mf.Name)
        error("prodserver:mcp:EmptyToolDescription", "Empty tool " + ...
            "description for %s. Add descriptive comment to %s following " + ...
            "the function line.", fcn, mf.FullPath);
    end
    definition.tools.description = ...
        prodserver.mcp.internal.encodingDescription(desc, opts.encoding);

    % MPS mapping of tool name to callable MATLAB function
    definition.signatures.(tool).function = mf.Name;
    definition.signatures.(tool).encoding = string(opts.encoding);

    % Heuristic searching about for comments that describe each input and
    % output argument.
    [in,out,inHasNVP] = parameterDescription(mf);

    % Enumerate externalized inputs and outputs
    externalIn = string.empty; 
    externalOut = string.empty;
    if ~isempty(opts.defs)
        if hasField(opts.defs,"inputSchema")
            externalIn = fieldnames(opts.defs.inputSchema);
        end
        if hasField(opts.defs,"outputSchema")
            externalOut = fieldnames(opts.defs.outputSchema);
        end
    end

    % Define inputs
    definition = defineParameters(definition,tool,"input",in, ...
        mf.Signature.Inputs,opts.typemap,opts.stage,opts.encoding,...
        externalIn);
 
    % Define outputs
    definition = defineParameters(definition,tool,"output",out, ...
        mf.Signature.Outputs,opts.typemap,opts.stage,opts.encoding, ...
        externalOut);

    % Add $defs to the definition. Since the definition is a structure,
    % we can't use $defs as a field name, as it is not a valid MATLAB
    % variable name. (This will require fix-up when description is returned
    % as JSON from server.)
    if ~isempty(opts.defs)
        definition.tools.inputSchema.(MCPConstants.DefsField) = opts.defs;
        if hasField(opts.defs,"outputSchema")
            external = fieldnames(opts.defs.outputSchema);
            for n = 1:numel(external)
                definition.tools.inputSchema.properties.(external{n}).writeOnly = true;
            end
        end
    end

    % Remove annotations in the parameter definitions of the description.
    % We use them internally to manage some wire-encoding decisions, but
    % they apparently confuse Claude, so we remove them here.
    %definition = prodserver.mcp.internal.removeField(definition,"annotation");
end

function definition = defineParameters(definition,tool,io,descriptions, ...
    signature,typemap,stage,encoding,external)
% Define a set of parameters, either input or output. Use introspection to
% collect parameter names and types. metafunction doesn't support parameter
% descriptions yet so they are extracted using a heuristic process.
%
%  definition: Structure capturing all knowledge about the tool. This
%      function adds information about parameters.
%  tool: Name of the tool.
%  io: "input" or "output" -- the group of parameters we're processing.
%  descriptions: Parameter descriptions extracted from function text.
%  signature: metafunction data on the group of parameters.
%  typemap: Maps "extra" MATLAB types to JSONRPC types. A structure.
%  stage: Stage of the build process.

    import prodserver.mcp.internal.r1_7_1.MCPConstants
    import prodserver.mcp.internal.r1_7_1.internal.ParameterKind
    import prodserver.mcp.jsonrpc.argumentDeclaration
    import prodserver.mcp.jsonrpc.explainWireEncoding
    import prodserver.mcp.jsonrpc.argumentSchema

    % Set schema name based on parameter group -- input or output.
    if strcmp(io,"input")
        schemaName = "inputSchema";
    elseif strcmp(io,"output")
        schemaName = "outputSchema";
    end

    % User-specified schema data may be present in the description. Extract
    % it from the comments and insert it into the descriptions structure.
    % Also inject a comment explaining how to manage the wire encoding.
    if ~isempty(descriptions)
        descriptions = argumentSchema(descriptions);
        if encoding == prodserver.mcp.internal.r1_7_1.WireEncoding.Invertible
            descriptions = explainWireEncoding(descriptions,io,external);
        end
    end

    % Collect argument information from metafunction data.
    [parameters,required,kind,order,group,validation,default,type] = ...
        argumentDeclaration(signature,descriptions,encoding,stage,typemap,io);

    % Populate MATLAB signature structure with MATLAB native types: the
    % declared classes, "" where there is none.
    if ~isempty(parameters)
        name = string(fieldnames(parameters));
        type = type(:);
        definition.signatures.(tool).(io).name = name;
        definition.signatures.(tool).(io).type = type;
        definition.signatures.(tool).(io).kind = kind;
        definition.signatures.(tool).(io).order = order;
        definition.signatures.(tool).(io).group = group;
        definition.signatures.(tool).(io).validation = validation;
        definition.signatures.(tool).(io).default = default;
    end

    % A %#schema that replaces the generated one is the user's alone (see
    % below). mcpArgumentTypes removes the record of where it came from.
    replaced = string.empty;
    if ~isempty(parameters)
        for name = string(fieldnames(parameters))'
            if prodserver.mcp.internal.hasField(parameters.(name), "schema.origin") && ...
                    parameters.(name).schema.origin == prodserver.mcp.internal.r1_7_1.internal.SchemaOrigin.Client
                replaced(end+1) = name; %#ok<AGROW>
            end
        end
    end

    % Convert MATLAB types to compatible JSON types
    parameters = mcpArgumentTypes(parameters,typemap);

    % Plain JSON writes an output's NaN as null, and Inf and -Inf as text,
    % so its numbers may be either. (The invertible encoding has its own
    % forms for them.)
    if strcmp(io,"output") && encoding == prodserver.mcp.internal.r1_7_1.WireEncoding.JSON && ...
            ~isempty(parameters)
        for name = setdiff(string(fieldnames(parameters))', replaced)
            parameters.(name) = prodserver.mcp.jsonrpc.allowNonFiniteNumbers( ...
                parameters.(name));
        end
    end

    % A wrapped parameter that may be a scalar may also be sent bare, as the
    % wire-encoding rules say -- and a scalar output is. Now, not in
    % argumentDeclaration: the bare forms need the JSON types just set.
    % Only the invertible encoding has a wrapper; under JSON, a struct with
    % a data field is just a struct.
    if encoding == prodserver.mcp.internal.r1_7_1.WireEncoding.Invertible
        for k = 1:numel(signature)
            name = signature(k).Identifier.Name;
            sz = [];
            if prodserver.mcp.internal.hasField(signature(k), "Validation.Size")
                sz = signature(k).Validation.Size;
            end
            parameters.(name) = prodserver.mcp.jsonrpc.allowBareForms( ...
                parameters.(name), prodserver.mcp.internal.r1_7_1.jsonrpc.WireShape.fromSize(sz));
        end
    end
    
    % Description of parameters
    definition.tools.(schemaName) = ...
        prodserver.mcp.internal.parameterObject(parameters, required, kind);
    % Ideally we'd add this, but some LLMs (Gemini!) choke on the
    % "additionalProperties" field.
    %definition.tools.(schemaName).additionalProperties = false;
end

function pt = parameterTypeName(param,name)
% Get or set parameter type name. 
%    pt = parameterTypeName(param)      : Get name of parameter's type
%        Returns existing name.
%
%    pt = parameterTypeName(param,name) : Set name of parameter's type
%        Returns modified parameter structure.

    import prodserver.mcp.internal.r1_7_1.MCPConstants

    % The location of the actual type of the parameter depends on the wire
    % encoding. If we're using the invertible encoding, the type is in the
    % properties sub-structure of the wrapper. Surface it. Use the
    % annotation field to determine if we're using the invertible encoding.
    wireEncoding = prodserver.mcp.jsonrpc.isInvertibleSchema(param);

    % A schema for a class JSON can't describe records the class itself.
    % See wireTypeSchema.
    if nargin == 1 && prodserver.mcp.internal.hasField(param, "schema.matlabClass")
        pt = param.schema.matlabClass;
        return
    end

    if nargin == 1

        % Remove wireEncoding wrapper, because we're looking for the actual
        % type, the wrapped type, not the wrapper type.
        if wireEncoding
            type = param.properties.data;
        else
            type = param;
        end

        % type will be simple string for scalar parameters and a
        % structure for array parameters. Return the type name of the
        % elements of the array or the scalar type name.
        if strcmpi(type.type,MCPConstants.Array)
            pt = type.items.type;
        else
            pt = type.type;
        end
    else
        if wireEncoding
            if strcmpi(param.properties.data.type,MCPConstants.Array)
                param.properties.data.items.type = name;
            else
                param.properties.data.type = name;
            end
        else
            if strcmpi(param.type,MCPConstants.Array)
                param.items.type = name;
            else
                param.type = name;
            end
        end
        pt = param;
    end
end

function parameters = mcpArgumentTypes(parameters,typemap)
% Final adjustment to create MCP-compatible schema. 

    import prodserver.mcp.internal.r1_7_1.MCPConstants
    import prodserver.mcp.internal.r1_7_1.internal.SchemaOrigin
    import prodserver.mcp.jsonrpc.jsonParameterType

    name = string(fieldnames(parameters));
    for n = 1:numel(name)
        % A schema for a class JSON can't describe already has JSON types.
        if isfield(parameters.(name(n)).schema,"matlabClass")
            parameters.(name(n)) = rmfield(parameters.(name(n)),"schema");
            continue
        end

        % A %#schema with no single type -- a union, or a list of types --
        % has none to reconcile with the declaration: it is used as given.
        % (Under plain JSON only: argumentDeclaration refuses it under the
        % invertible encoding.)
        % Its items, if the argument block's size gave it some, still name
        % the declared class, which must become a JSON type.
        if ~hasSingleType(parameters.(name(n)))
            p = rmfield(parameters.(name(n)),"schema");
            if prodserver.mcp.internal.hasField(p, "items.type") && ...
                    (ischar(p.items.type) || isStringScalar(p.items.type)) && ...
                    ~prodserver.mcp.validation.isJsonSchemaType(p.items.type)
                p.items.type = jsonParameterType(p.items.type, typemap);
            end
            parameters.(name(n)) = p;
            continue
        end

        % Find the type name for this parameter.
        t = parameterTypeName(parameters.(name(n)));

        switch parameters.(name(n)).schema.origin
            case SchemaOrigin.Introspection
                % Expect MATLAB type
                t = jsonParameterType(t,typemap);
            case SchemaOrigin.Hybrid
                % Allow MATLAB or JSON type
                if prodserver.mcp.validation.isJsonSchemaType(t) == false
                    t = jsonParameterType(t,typemap);
                end
            case SchemaOrigin.Client
                % Require JSON type.
                prodserver.mcp.validation.mustBeJsonSchemaType(t);
        end

        % Remove the schema field because it is not part of the JSON
        % schema. Take the schema out of the schema. :-)
        parameters.(name(n)) = rmfield(parameters.(name(n)),"schema");

        if isempty(t) || strlength(t) == 0
            badType = parameterTypeName(parameters.(name(n)));
            error("prodserver:mcp:IncompatibleArgumentType", ...
                "Parameter '%s' has unsupported MATLAB type '%s'. Valid " + ...
                "types include %s.", name(n), badType, ...
                prodserver.mcp.internal.r1_7_1.jsonrpc.WireSupport.supportedClasses());
        end

        % Array and scalar have different representation. And wireEncoding
        % stores the type name in a more complex structure. So defer to a
        % method that knows all about the structure.
        parameters.(name(n)) = parameterTypeName(parameters.(name(n)),t);
    end
end


function tf = hasSingleType(param)
% True if PARAM's schema names one type: its own, or, invertibly encoded,
% its wrapper's data's. An array's items, if they name a type, must name
% one too.
    s = param;
    if prodserver.mcp.jsonrpc.isInvertibleSchema(param) && ...
            prodserver.mcp.internal.hasField(param, "properties.data")
        s = param.properties.data;
    end
    single = @(t) ischar(t) || (isstring(t) && isscalar(t));
    tf = isstruct(s) && isfield(s, 'type') && single(s.type);
    if tf && prodserver.mcp.internal.hasField(s, "items.type")
        tf = single(s.items.type);
    end
end
