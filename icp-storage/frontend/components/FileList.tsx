'use client'

import { useState, useEffect } from 'react'
import { listFiles, FileMetadata } from '@/utils/api'

interface FileListProps {
  refreshTrigger: number
  onFileSelect: (fileId: number) => void
  selectedFileId: number | null
}

export default function FileList({ refreshTrigger, onFileSelect, selectedFileId }: FileListProps) {
  const [files, setFiles] = useState<FileMetadata[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    loadFiles()
  }, [refreshTrigger])

  const loadFiles = async () => {
    try {
      setLoading(true)
      setError(null)
      const fileList = await listFiles()
      setFiles(fileList)
    } catch (err) {
      console.error('Failed to load files:', err)
      setError('ファイル一覧の取得に失敗しました')
    } finally {
      setLoading(false)
    }
  }

  const formatDate = (timestamp: bigint) => {
    const date = new Date(Number(timestamp) / 1000000)
    return date.toLocaleString('ja-JP')
  }

  const formatSize = (bytes: bigint) => {
    const mb = Number(bytes) / 1024 / 1024
    return `${mb.toFixed(2)} MB`
  }

  if (loading) {
    return (
      <div className="flex items-center justify-center py-8">
        <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
      </div>
    )
  }

  if (error) {
    return (
      <div className="p-4 bg-red-50 border border-red-200 rounded-lg">
        <p className="text-sm text-red-600">{error}</p>
      </div>
    )
  }

  if (files.length === 0) {
    return (
      <div className="text-center py-8 text-gray-500">
        ファイルがありません
      </div>
    )
  }

  return (
    <div className="space-y-2 max-h-96 overflow-y-auto">
      {files.map((file) => (
        <div
          key={file.id}
          onClick={() => onFileSelect(Number(file.id))}
          className={`p-4 border rounded-lg cursor-pointer transition-colors ${
            selectedFileId === Number(file.id)
              ? 'border-blue-500 bg-blue-50'
              : 'border-gray-200 hover:border-blue-300 hover:bg-gray-50'
          }`}
        >
          <div className="flex items-start justify-between">
            <div className="flex-1 min-w-0">
              <h3 className="font-semibold text-gray-900 truncate">
                {file.name}
              </h3>
              <p className="text-sm text-gray-600 mt-1">
                グループID: {String(file.groupId)}
              </p>
              <div className="flex gap-4 mt-2 text-xs text-gray-500">
                <span>{formatSize(file.totalSize)}</span>
                <span>{file.chunkCount} チャンク</span>
              </div>
              <p className="text-xs text-gray-400 mt-1">
                {formatDate(file.uploadedAt)}
              </p>
            </div>
            <div className="ml-4">
              {file.isComplete ? (
                <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800">
                  完了
                </span>
              ) : (
                <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-yellow-100 text-yellow-800">
                  処理中
                </span>
              )}
            </div>
          </div>
        </div>
      ))}
    </div>
  )
}
