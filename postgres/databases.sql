-- One database per service: neither can read what belongs to the other.
CREATE ROLE ledger LOGIN PASSWORD 'ledger';
CREATE DATABASE ledger OWNER ledger;
REVOKE ALL ON DATABASE ledger FROM PUBLIC;

CREATE ROLE goals LOGIN PASSWORD 'goals';
CREATE DATABASE goals OWNER goals;
REVOKE ALL ON DATABASE goals FROM PUBLIC;
