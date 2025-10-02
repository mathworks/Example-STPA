% This is a light-weight tracability graph.
% Copyright 2023-2025, The MathWorks, Inc.
hui = makeGui();
btnSyncPressed(); % init

% send test data to HTML view
%nodes = jsondecode('[{"id":"Microsoft", "details": "software giant", "group": "software"},{"id":"Amazon", "emph": true},{"id":"HTC"},{"id":"Samsung"},{"id":"Apple"},{"id":"Motorola"},{"id":"Nokia"},{"id":"Kodak"},{"id":"Barnes & Noble"},{"id":"Foxconn"},{"id":"Oracle"},{"id":"Google"},{"id":"Inventec"},{"id":"LG"},{"id":"RIM"},{"id":"Sony"},{"id":"Qualcomm"},{"id":"Huawei"},{"id":"ZTE"},{"id":"Ericsson"}]');
%edges = jsondecode('[{"source":"Microsoft","target":"Amazon","type":"licensing"},{"source":"Microsoft","target":"HTC","type":"licensing"},{"source":"Samsung","target":"Apple","type":"suit"},{"source":"Motorola","target":"Apple","type":"suit"},{"source":"Nokia","target":"Apple","type":"resolved"},{"source":"HTC","target":"Apple","type":"suit"},{"source":"Kodak","target":"Apple","type":"suit"},{"source":"Microsoft","target":"Barnes & Noble","type":"suit"},{"source":"Microsoft","target":"Foxconn","type":"suit"},{"source":"Oracle","target":"Google","type":"suit"},{"source":"Apple","target":"HTC","type":"suit"},{"source":"Microsoft","target":"Inventec","type":"suit"},{"source":"Samsung","target":"Kodak","type":"resolved"},{"source":"LG","target":"Kodak","type":"resolved"},{"source":"RIM","target":"Kodak","type":"suit"},{"source":"Sony","target":"LG","type":"suit"},{"source":"Kodak","target":"LG","type":"resolved"},{"source":"Apple","target":"Nokia","type":"resolved"},{"source":"Qualcomm","target":"Nokia","type":"resolved"},{"source":"Apple","target":"Motorola","type":"suit"},{"source":"Microsoft","target":"Motorola","type":"suit"},{"source":"Motorola","target":"Microsoft","type":"suit"},{"source":"Huawei","target":"ZTE","type":"suit"},{"source":"Ericsson","target":"ZTE","type":"suit"},{"source":"Kodak","target":"Samsung","type":"resolved"},{"source":"Apple","target":"Samsung","type":"suit"},{"source":"Kodak","target":"RIM","type":"suit"},{"source":"Nokia","target":"Qualcomm","type":"suit"}]');
%updateGraph(hui, nodes, edges);

function handleGraphEvent(~,event)
    % callback when graph is clicked
    edata = jsondecode(event.HTMLEventData);
    if strcmp('node', event.HTMLEventName)
        disp(['clicked node ' convertStringsToChars(edata.id)]);
        if isfield(edata, 'cmd')
            if ~isempty(edata.cmd) && ~navigateFromString(edata.cmd)
                error(['unknown cmd: ' edata.cmd]);
            end
        end
        if isfield(edata, 'keyShift') && edata.keyShift
            btnSyncPressed();  % focus on the new selection
        end
    elseif strcmp('edge', event.HTMLEventName)
        disp('clicked edge')
    end

    function found = navigateFromString(cmdstring)
        % this is to avoid eval()
        found = false;
        parts = regexp(cmdstring, '([\w.]+)*\((.*)\)', 'tokens', 'once');
        if ~isempty(parts)
            fun = parts{1};
            arglist = parts{2};
            args = strsplit(arglist(2:end-1),"','", 'CollapseDelimiters', false); % no commas expected in args
            if strcmp(fun,'rmi.navigate') && numel(args) > 4
                rmi.navigate(args{1}, args{2}, args{3}, args{4}, args{5});
                found = true;
            elseif startsWith(fun,'slreq.adapters') && endsWith (fun, 'navigate') && numel(args) > 3
                feval(fun, args{1}, args{2}, args{3}, args{4});
                found = true;
            end
        end
    end
end

%#ok<*AGROW>
function btnSyncPressed(src,event) %#ok<INUSD>
    groupByArtifact = true;
    
    [sheets, rows] = getSelectedSheetsAndRows();
    if ~isempty(sheets)
        % -- check: selection should be in one sheet only
        assert(isscalar(unique(cellfun(@(x)x.FileName, sheets, 'UniformOutput',false))));
        sheet = sheets{1};
        %% create nodes and edges for the selected rows
        edges = [];
        nodes = [];
        existingNodes = {};
        for row = rows
            [iLinks,oLinks,iLinkCells,oLinkCells] = getAllLinksInRow(sheet, row);
            [cmdi,obji,resi] = getLinkData(iLinks, 'source');
            [cmdfi,focusi] = getLinkData(iLinks, 'dest'); % myself
            [cmdo,objo,reso] = getLinkData(oLinks, 'dest'); 
            [cmdfo,focuso] = getLinkData(oLinks, 'source'); % myself
            % -- selected row itself needs a node:
            focusnodes = [];
            if ~isempty(focusi)
                focusnodes = makeNodes(focusi(1), cmdfi(1), true, groupByArtifact);
            elseif ~isempty(focuso)
                focusnodes = makeNodes(focuso(1), cmdfo(1), true, groupByArtifact);
            end
            nodes = [nodes, focusnodes];
            % lookup which nodes are dominant...we draw them differently
            domnodes = extract_dominant_nodes([iLinkCells, oLinkCells]);
            if ~isempty(focusnodes)
                domnodes = [domnodes, [focusnodes.id]];  % just looks better
            end
            % nodes and edges for the link dest/sources
            if ~isempty(obji)
                nodes = [nodes makeNodes(obji, cmdi, false, groupByArtifact)];
                edges = [edges makeEdges(obji, repmat(focusi(1), size(obji)), resi, domnodes, groupByArtifact)];
            end
            if ~isempty(objo)
                nodes = [nodes makeNodes(objo, cmdo, false, groupByArtifact)];
                edges = [edges makeEdges(repmat(focuso(1), size(objo)), objo, reso, domnodes, groupByArtifact)];
            end
        end
        updateGraph(makeGui(), nodes, edges);
    end

    function dominant = extract_dominant_nodes(rowsorcells_with_links)
        % dirty hack: we are looking into the cells that have links, to see
        % if their description contains a row descriptor that tells us
        % about which linked row is the dominant one. This data is written 
        % by the sheet update callbacks, e.g., updateThreatScenarios.m
        is_cell = cellfun(@(x) isa(x, 'safetyAnalysisMgr.SpreadsheetCell'), rowsorcells_with_links);
        descs = cellfun(@(x) string(x.Description), rowsorcells_with_links(is_cell));
        dominant = arrayfun(@parse_dominfo, descs, "UniformOutput",false);
        dominant = vertcat(dominant{:})'; % make 1D col array
        if isempty(dominant)
            dominant = {};
        end
        function dd = parse_dominfo(onestring)
            dd = regexp(onestring, "dominant: (\w+:\d+(\s*,\s*\w+:\d+)*)", 'tokens');
            if ~isempty(dd)
                dd = strip(split(dd{1}, ","));
                dd = strrep(dd, ":", "."); % in graph, we use a DOT to build node ID
            end
        end
    end

    function [cmd, obj, lresd, ltype] = getLinkData(links, direction)
        if strcmp('source', direction)
            cmd = arrayfun(@(x) x.getSourceOpenCommand(), links, 'UniformOutput', false);
            obj = arrayfun(@(x) x.source, links, 'UniformOutput',false);
        else
            cmd = arrayfun(@(x) x.getDestinationOpenCommand(), links, 'UniformOutput', false);
            obj = arrayfun(@(x) x.destination, links, 'UniformOutput',false);
        end
        lresd = arrayfun(@(x) x.isResolved, links, 'UniformOutput',false);
        ltype = arrayfun(@(x) x.Type, links, 'UniformOutput',false);
    end

    function [nid, nlbl, err] = nodeId(linkNode, parent)
        % make a unique ID for the link targets/sources
        % if parent=true, creates an ID for the node's parent
        if nargin < 2
            parent = false;
        end
        err = false;
        [~,base_artifact] = fileparts(linkNode.artifact);
        if parent
            % the parent of the node is its ARTIFACT NAME
            nid = base_artifact;
            nlbl = nid;
        else
            nid = [base_artifact '.' linkNode.id]; % default
            nlbl = linkNode.id; % default
            if strcmp(linkNode.domain, 'linktype_rmi_safetymanager')
                linkedObj = slreq.structToObj(linkNode);
                rownum = "??";
                if ~isempty(linkedObj)
                    % no matter what it is linking to...just extract row,
                    % not column number
                    if isa(linkedObj,'safetyAnalysisMgr.SpreadsheetRow')
                        %% try to look up a better name for the row
                        rownum = string(linkedObj.Index);
                        colnum = getSummaryColumn(linkedObj.getSpreadsheet);
                        if ~isempty(colnum)
                            nlbl = string(linkedObj.getCell(colnum).Value);
                        else
                            nlbl = rownum;
                        end
                    elseif isa(linkedObj,'safetyAnalysisMgr.SpreadsheetCell')
                        rownum = string(linkedObj.Row);
                        colnum = getSummaryColumn(linkedObj.getSpreadsheet);
                        if ~isempty(colnum)
                            nlbl = string(linkedObj.getSpreadsheet.getCell(linkedObj.Row,colnum).Value);
                        else
                            nlbl = rownum;
                        end
                    else
                        nlbl = "??";
                    end
                else
                    nlbl = "??";
                    err = true;
                end
                nid = convertCharsToStrings(base_artifact) + "." + rownum;
            elseif strcmp(linkNode.domain, 'linktype_rmi_simulink')
                linkedComp = slreq.structToObj(linkNode);
                if ~isempty(linkedComp)
                    % for model links, we identify the BLOCK NAME
                    nlbl = get(linkedComp, 'Name');
                else
                    nlbl = "??";
                    err = true;
                end
            end
        end
    end

    function graphNodes = makeNodes(linkNodes, cmdNav, focus, makeGroups)
        % create struct (array) describing the graph nodes.
        % creates extra nodes that represent the artifacts of the links.
        function gnode = makeNode(ident, artf, label, cmd, focus, err, size)
            [~, group] = fileparts(artf);
            % data for a single node
            gnode.id = ident;
            gnode.label = label;
            gnode.group = group;
            gnode.details = artf;
            gnode.focus = focus;
            gnode.size = size;
            gnode.cmd = cmd;
            gnode.err = err;
        end
        if nargin < 3
            focus = false;
        end
        if nargin < 4
            makeGroups = true;
        end
        graphNodes = {};
        for ll = 1:numel(linkNodes)
            artifact = linkNodes{ll}.artifact;
            % node for group
            if makeGroups
                [gid, glbl] = nodeId(linkNodes{ll}, true);
                if ~ismember(gid, existingNodes)
                    graphNodes{end+1} = makeNode(gid, artifact, glbl, "", false, false, 2);
                    existingNodes = [existingNodes, convertStringsToChars(gid)]; 
                end
            end
            % node itself
            [nid, nlbl, err] = nodeId(linkNodes{ll}, false);
            if ~makeGroups
                [~, glbl] = fileparts(artifact);
                nlbl = [glbl nlbl];
            end
            if ~ismember(nid, existingNodes)
                graphNodes{end+1} = makeNode(nid, artifact, nlbl, cmdNav{ll}, focus, err, 1);
                existingNodes = [existingNodes, convertStringsToChars(nid)]; 
            end
            
        end
        graphNodes = cell2mat(graphNodes); % -> arr of struct
    end

    function graphEdges = makeEdges(nodeFrom, nodeTo, resolved, domNodes, viaGroups)
        % Create struct (array) describing the graph links/edges.
        % If "viaGroups" is true, links are routed via the respective
        % nodes' groups.
        assert(numel(nodeFrom) == numel(nodeTo));
        graphEdges = {};
        if nargin < 3
            resolved = repmat({false}, size(nodeFrom));
        end
        if nargin < 4
            viaGroups = [];
        end
        % --
        function link = makeEdge(ns, nt, ww, res)
            link.source = ns;
            link.target = nt;
            link.weight = ww;
            link.label = "";
            link.err = ~res;
        end
        weight0 = 2;
        for ll = 1:numel(nodeFrom)
            idFrom = nodeId(nodeFrom{ll});
            if viaGroups
                % put intermediate node if FROM is not focus node
                idGroup = nodeId(nodeFrom{ll}, true);
                isDom = ismember(idFrom, domNodes);
                weight = weight0 + double(isDom)*4;
                graphEdges{end+1} = makeEdge(idFrom, idGroup, weight0, true);
                idFrom = idGroup;
            end
            idTo = nodeId(nodeTo{ll});
            if viaGroups
                % put intermediate node if TO is not focus nodes
                idGroup = nodeId(nodeTo{ll}, true);
                isDom = ismember(idTo, domNodes);
                weight = weight0 + double(isDom)*4;
                graphEdges{end+1} = makeEdge(idGroup, idTo, weight, resolved{ll});            
                idTo = idGroup;
            end
            % finally, edge between them (or between groups)
            graphEdges{end+1} = makeEdge(idFrom, idTo, weight, resolved{ll});
        end
        graphEdges = cell2mat(graphEdges); % -> arr of struct
    end
end

function colnum = getSummaryColumn(sheet)    
    % if sheet has attribute "ColumnSummary", return its index. 
    % Otherwise, look for column "Summary" and return that.
    try
        colname = getDocumentAttribute(sheet, "ColumnSummary");
    catch
        colname = 'Summary';
    end
    colnum = find(strcmp(sheet.getColumnLabels,colname),1,'first');
end

function updateGraph(hui, nodes, edges)
    %% send new graph data to HTML
    disp('Update graph!');
    % interfaces always needs arrays. 
    if isscalar(nodes)
        data.nodes = num2cell(nodes);
    else
        data.nodes = nodes;
    end
    if isscalar(edges)
        data.edges = num2cell(edges);
    else
        data.edges = edges;
    end
    hui.Data = jsonencode(data);
end

function hui = makeGui()
figName = 'SAM Dependency Graph';

% create only if not existing
fui = findall(groot, 'Type', 'figure', 'Name', figName);
if isempty(fui)
    initialSize = [2 2 600 800];
    fui = uifigure('Name', figName, 'Position', initialSize);
    lTop = uigridlayout(fui,[2 1]);
    lTop.RowHeight = {30,'1x'};
    
    % controls
    lControls = uigridlayout(lTop, [1 2]);
    lControls.RowHeight = {20};
    lControls.Layout.Row = 1;
    lControls.Layout.Column = 1;
    btn = uibutton(lControls);
    btn.Text = "Sync";
    btn.ButtonPushedFcn = @btnSyncPressed;
    btn.Layout.Row = 1;
    btn.Layout.Column = 1;
    uilabel(lControls, "Text", "To draw graph, select spreadsheet cells and click 'Sync'");
    
    % HTML view
    hui = uihtml(lTop, 'Position', initialSize);
    hui.Layout.Row = 2;
    hui.Layout.Column = 1;
    hui.HTMLSource = fullfile(fileparts(mfilename('fullpath')), "samGraph.html");
    hui.HTMLEventReceivedFcn = @handleGraphEvent; % JS->ML callback
else
    % get existing HTML
    hui = fui.Children.Children(2);
end
end
