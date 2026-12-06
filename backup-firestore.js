const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

// Inicializar Firebase (usa credenciales del proyecto)
const serviceAccount = require('./pronto-delivery-services-firebase-adminsdk.json');

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

const db = admin.firestore();

async function backupFirestore() {
  try {
    console.log('📦 Iniciando backup de Firestore...');
    
    const backupDir = './firestore-backup-' + new Date().toISOString().split('T')[0];
    if (!fs.existsSync(backupDir)) {
      fs.mkdirSync(backupDir);
    }

    const collections = await db.listCollections();
    let totalDocs = 0;

    for (const collection of collections) {
      console.log(`📁 Exportando colección: ${collection.id}`);
      
      const snapshot = await collection.get();
      const data = [];

      snapshot.forEach(doc => {
        data.push({
          id: doc.id,
          ...doc.data()
        });
      });

      const fileName = path.join(backupDir, `${collection.id}.json`);
      fs.writeFileSync(fileName, JSON.stringify(data, null, 2));
      
      console.log(`✓ ${collection.id}: ${data.length} documentos guardados`);
      totalDocs += data.length;
    }

    console.log(`\n✅ Backup completado!`);
    console.log(`📊 Total: ${totalDocs} documentos`);
    console.log(`📁 Guardado en: ${backupDir}`);
    
    process.exit(0);
  } catch (error) {
    console.error('❌ Error en backup:', error);
    process.exit(1);
  }
}

backupFirestore();
