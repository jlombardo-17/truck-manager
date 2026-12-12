import { defineRailway, github, mysql, project, service, volume } from "railway/iac";

export default defineRailway(() => {
  const MySQL = mysql("MySQL", { region: "us-west2", volume: { allowOnlineResize: true, region: "us-west2", sizeMB: 5000 } });
  MySQL.deploy = { multiRegionConfig: { "us-west2": { numReplicas: 1 } }, startCommand: "docker-entrypoint.sh mysqld --innodb-use-native-aio=0 --disable-log-bin --performance_schema=0 --innodb-buffer-pool-size=1G" };
  MySQL.networking = { privateNetworkEndpoint: "mysql" };
  const mysqlVolumeOovd = volume("mysql-volume-Oovd", { alerts: { usage: { "100": {}, "80": {}, "95": {} } }, allowOnlineResize: true, region: "us-west2", sizeMB: 500 });
  const truckManagerBack = service("truck-manager-back", {
    source: github("jlombardo-17/truck-manager", { branch: "main", checkSuites: false }),
    build: { buildCommand: "cd backend && npm ci && npm run build", builder: "NIXPACKS" },
    start: "cd backend && node dist/main",
    healthcheck: "/health",
    healthcheckTimeout: 300,
    replicas: { "us-west2": 1 },
    networking: { privateNetworkEndpoint: "truck-manager" },
  });
  const truckManagerFront = service("truck-manager-front", {
    source: github("jlombardo-17/truck-manager", { branch: "main", checkSuites: false, rootDirectory: "/frontend" }),
    build: { buildEnvironment: "V3", builder: "DOCKERFILE", dockerfilePath: "/frontend/Dockerfile", watchPatterns: ["/frontend/**"] },
    replicas: { "us-west2": 1 },
  });

  return project("melodious-creativity", {
    variables: { managed: false },
    resources: [MySQL, truckManagerBack, truckManagerFront, mysqlVolumeOovd],
  });
});
