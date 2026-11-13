BOLT = BOLT or {};
BOLT.utils = BOLT.utils or {};

-- USAGE --

--  1. read contents of current debug log into table
--  local writeTable = BOLT.utils.readFile("LCJ80", "debug_log.txt")

--  2. append to debug log with v, a string
--  writeTable[#writeTable+1] = v

--  3. Once you have recorded everything you want to write, call writeFile
--  BOLT.utils.writeFile(writeTable, "LCJ80", "debug_log.txt")

function BOLT.utils.readFile(modID, fileName)
    local fileTable = {}
    local readFile = getModFileReader(modID, fileName, true)
    local scanLine = readFile:readLine()
    while scanLine do
        fileTable[#fileTable+1] = scanLine
        scanLine = readFile:readLine()
        if not scanLine then break end
    end
    readFile:close()
    return fileTable
end

function BOLT.utils.writeFile(tableToWrite, modID, fileName)
    local writeFile = getModFileWriter(modID, fileName, true, false)
    for i = 1,#tableToWrite do
        writeFile:write(tableToWrite[i].."\r\n");
    end
    writeFile:close();
end

function BOLT.utils.parseTable(t, indent)
    local toPrint = string.rep(" ", indent) .. "{\r\n"
    indent = indent + 2
    for k, v in pairs(t) do
        toPrint = toPrint .. string.rep(" ", indent)
        if (type(k) == "number") then
            toPrint = toPrint .. "[" .. k .. "] = "
        elseif (type(k) == "string") then
            toPrint = toPrint .. k .. "= "
        end

        if (type(v) == "number") then
            toPrint = toPrint .. v .. ",\r\n"
        elseif (type(v) == "string") then
            toPrint = toPrint .. "\"" .. v .. "\",\r\n"
        elseif (type(v) == "table") then
            toPrint = toPrint .. parseTable(v, indent + 2) .. ",\r\n"
        else
            toPrint = toPrint .. "\"" .. tostring(v) .. "\",\r\n"
        end
    end
    toPrint = toPrint .. string.rep(" ", indent-2) .. "}"
    return toPrint 
end