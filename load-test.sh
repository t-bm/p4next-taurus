#!/bin/bash

echo "EXEC_ID:: ${EXEC_ID}"
echo "EXEC_SCRIPT:: ${EXEC_SCRIPT}"
echo "EXEC_FILE:: ${EXEC_FILE}"
echo "TASK_NUMBER:: ${TASK_NUMBER}"
echo "S3_BUCKET:: ${S3_BUCKET}"
echo "TABLE_TASK_STATUS:: ${TABLE_TASK_STATUS}"
echo "TABLE_EXECUTION:: ${TABLE_EXECUTION}"
echo "REGION_TABLE:: ${REGION_TABLE}"
echo "ATTRIBUTE_START_TIME:: ${ATTRIBUTE_START_TIME}"
echo "ATTRIBUTE_END_TIME:: ${ATTRIBUTE_END_TIME}"
echo "TASK_STATUS_RUNNING_TEST:: ${TASK_STATUS_RUNNING_TEST}"
echo "TASK_STATUS_FINISHED_TEST:: ${TASK_STATUS_FINISHED_TEST}"
echo "LISTENER_API_METRICS:: ${LISTENER_API_METRICS}"
echo "LISTENER_WINDOW_MODE:: ${LISTENER_WINDOW_MODE}"
echo "LISTENER_WINDOW_TIMED_SIZE:: ${LISTENER_WINDOW_TIMED_SIZE}"
echo "LISTENER_WINDOW_FIXED_SIZE:: ${LISTENER_WINDOW_FIXED_SIZE}"

# Copy *.jar to JMeter library path. See the Taurus JMeter path: https://gettaurus.org/docs/JMeter/
JMETER_LIB_PATH=`find ~/.bzt/jmeter-taurus -type d -name "lib"`
echo "cp $PWD/*.jar $JMETER_LIB_PATH"
cp $PWD/*.jar $JMETER_LIB_PATH

echo "Download Scenario e script"
aws s3 cp s3://$S3_BUCKET/config/$EXEC_ID.json test.json
aws s3 cp s3://$S3_BUCKET/script/$EXEC_SCRIPT.jmx ./

#Caso tenha demais arquivos para execução
if [ "$EXEC_FILE" != "" ]; then
  aws s3 cp s3://$S3_BUCKET/file/$EXEC_FILE.zip ./
  unzip $EXEC_FILE.zip
fi

#Download python script - 
if [ -z "$IPNETWORK" ]; then
    python3 $SCRIPT
else 
    python3 $SCRIPT $IPNETWORK $IPHOSTS
fi

#Atualiza status da task
aws dynamodb update-item \
  --region $REGION_TABLE \
	--table-name $TABLE_TASK_STATUS \
	--key "{\"execId\":{\"S\":\"$EXEC_ID\"}, \"taskId\":{\"S\":\"$TASK_NUMBER\"}}" \
	--update-expression 'SET #status = :status' \
	--expression-attribute-names {\"\#status\":\"status\"} \
	--expression-attribute-values {\":status\":{\"S\":\"$TASK_STATUS_RUNNING_TEST\"}}

#Caso seja a task 01, Atualiza startTime da execução
INICIO=$(date '+%Y-%m-%d %H:%M:%S' -u)
echo "Data inicio exec: $INICIO"
if [ "$TASK_NUMBER" == "01" ]; then
  aws dynamodb update-item \
    --region $REGION_TABLE \
    --table-name $TABLE_EXECUTION \
    --key "{\"execId\":{\"S\":\"$EXEC_ID\"}}" \
    --update-expression 'SET #startTime = :startTime' \
    --expression-attribute-names "{\"#startTime\":\"$ATTRIBUTE_START_TIME\"}" \
    --expression-attribute-values "{\":startTime\":{\"S\":\"$INICIO\"}}"
fi

echo "Executando Teste"
bzt test.json -o modules.console.disable=true
exitCodeBzt=$?
echo "---------------EXIT CODE DA EXECUCAO---------------"
echo $exitCodeBzt
echo "---------------EXIT CODE DA EXECUCAO---------------"

#Atualiza finalização da execução, como todas tasks atualizarão, ficará com a data que demorar mais
FIM=$(date '+%Y-%m-%d %H:%M:%S' -u)
echo "Data fim exec: $FIM"
aws dynamodb update-item \
  --region $REGION_TABLE \
  --table-name $TABLE_EXECUTION \
  --key "{\"execId\":{\"S\":\"$EXEC_ID\"}}" \
  --update-expression 'SET #endTime = :endTime' \
  --expression-attribute-names "{\"#endTime\":\"$ATTRIBUTE_END_TIME\"}" \
  --expression-attribute-values "{\":endTime\":{\"S\":\"$FIM\"}}"

#Atualiza status da task
aws dynamodb update-item \
  --region $REGION_TABLE \
	--table-name $TABLE_TASK_STATUS \
	--key "{\"execId\":{\"S\":\"$EXEC_ID\"}, \"taskId\":{\"S\":\"$TASK_NUMBER\"}}" \
	--update-expression 'SET #status = :status, #exitCode = :exitCode' \
	--expression-attribute-names "{\"#status\":\"status\" , \"#exitCode\":\"exitCode\"}" \
	--expression-attribute-values "{\":status\":{\"S\":\"$TASK_STATUS_FINISHED_TEST\"}, \":exitCode\":{\"S\":\"$exitCodeBzt\"}}"

#Copia para S3 os arquivos de log do jmeter e taurus
if [ -f /tmp/artifacts/bzt.log ]; then
  echo "Uploading /tmp/artifacts/bzt.log"
  #Copia as ultimas 1000 linhas, caso seja maior
  #tail -n 1000 /tmp/artifacts/bzt.log >> /tmp/artifacts/bzt_m.log
  aws s3 cp /tmp/artifacts/bzt.log s3://$S3_BUCKET/result/${EXEC_ID}/${TASK_NUMBER}/bzt.log
else
  echo "Log nao encontrada /tmp/artifacts/bzt.log"
fi

if [ -f /tmp/artifacts/jmeter.log ]; then
  echo "Uploading /tmp/artifacts/jmeter.log"
  #Copia as ultimas 1000 linhas, caso seja maior
  #tail -n 1000 /tmp/artifacts/jmeter.log >> /tmp/artifacts/jmeter_m.log
  aws s3 cp /tmp/artifacts/jmeter.log s3://$S3_BUCKET/result/${EXEC_ID}/${TASK_NUMBER}/jmeter.log
else
  echo "Log nao encontrada /tmp/artifacts/jmeter.log"
fi

if [ -f ./jmeter.log ]; then
  echo "Uploading ./jmeter.log"
  #Copia as ultimas 1000 linhas, caso seja maior
  #tail -n 1000 ./jmeter.log >> ./jmeter_m.log
  aws s3 cp ./jmeter.log s3://$S3_BUCKET/result/${EXEC_ID}/${TASK_NUMBER}/jmeter2.log
else
  echo "Log nao encontrada ./jmeter.log"
fi

if [ -f /tmp/artifacts/kpi.jtl ]; then
  echo "Uploading /tmp/artifacts/kpi.jtl como kpi.csv"
  aws s3 cp /tmp/artifacts/kpi.jtl s3://$S3_BUCKET/result/${EXEC_ID}/${TASK_NUMBER}/kpi.csv
else
  echo "kpi.jtl nao encontrada"
fi

if [ -f /tmp/artifacts/error.jtl ]; then
  echo "Uploading /tmp/artifacts/error.jtl"
  aws s3 cp /tmp/artifacts/error.jtl s3://$S3_BUCKET/result/${EXEC_ID}/${TASK_NUMBER}/error.jtl
else
  echo "error.jtl nao encontrada"
fi

#Copia para S3 os arquivos csv de resultado da execucao
#if [ -d ./Resultados/ ]; then
#  echo "Uploading pasta Resultados"
#  aws s3 cp ./Resultados/ s3://$S3_BUCKET/result/${EXEC_ID}/${TASK_NUMBER}/ --recursive
#else
#  echo "Pasta de resultados nao encontrada"
#fi

echo "EXECUÇÃO FINALIZADA"
