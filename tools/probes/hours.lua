-- How many game hours a probe simulates: love . --probe <name> --hours N,
-- else the H environment variable, else the probe's own default.
return function(default)
	return tonumber(_G.PROBE_HOURS or os.getenv('H') or default) or default
end
