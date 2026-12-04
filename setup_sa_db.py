import pyodbc

# Connect with Windows Auth first to check server name and configure 'sa'
conn = pyodbc.connect('DRIVER={ODBC Driver 17 for SQL Server};SERVER=localhost;DATABASE=master;Trusted_Connection=yes;TrustServerCertificate=yes;', autocommit=True)
cursor = conn.cursor()
cursor.execute("SELECT @@SERVERNAME, SERVERPROPERTY('MachineName'), SERVERPROPERTY('InstanceName')")
row = cursor.fetchone()
print('ServerName:', row[0], 'MachineName:', row[1], 'InstanceName:', row[2])

# Set sa password to 123456 and enable sa
try:
    cursor.execute("ALTER LOGIN sa WITH PASSWORD = '123456', CHECK_POLICY = OFF")
    cursor.execute("ALTER LOGIN sa ENABLE")
    print("sa login configured with password '123456' and enabled successfully!")
except Exception as e:
    print('Config sa error:', e)

conn.close()

# Now test logging in with sa / 123456
servers = ['MSI', 'localhost', '127.0.0.1']
if row[1]:
    servers.insert(0, str(row[1]))
if row[0]:
    servers.insert(0, str(row[0]))

success_srv = None
for srv in dict.fromkeys(servers):
    try:
        test_conn = pyodbc.connect(f"DRIVER={{ODBC Driver 17 for SQL Server}};SERVER={srv};DATABASE=HealthCareEcomDB;UID=sa;PWD=123456;TrustServerCertificate=yes;")
        c2 = test_conn.cursor()
        c2.execute('SELECT COUNT(*) FROM Users')
        print(f"Successfully connected to SQL Server using [{srv}] with user [sa] / password [123456]! Users count: {c2.fetchone()[0]}")
        test_conn.close()
        success_srv = srv
        break
    except Exception as e:
        print(f"Test connection with server={srv} failed: {e}")

print("FINAL WORKING SERVER FOR sa:", success_srv)
